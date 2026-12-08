import SwiftUI
import SwiftData
import UIKit
import LightKit

/// Stage 0 measurement demo: front camera + diffuser, 3 s countdown, 3 s sampling, median.
/// Also records calibration samples against a lux meter and exports them as CSV.
struct MeasureDemoView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CalibrationSample.takenAt, order: .reverse) private var samples: [CalibrationSample]

    @State private var meter = LightMeterService()
    @State private var diffuser: DiffuserKind = .copyPaper
    @State private var phase: Phase = .ready
    @State private var result: MeasureResult?
    @State private var referenceLuxText = ""
    @State private var spotName = ""
    @State private var message: String?
    @State private var measureTask: Task<Void, Never>?

    enum Phase: Equatable {
        case ready
        case countdown(Int)
        case sampling(Int)
        case finished
    }

    // Placeholder thresholds, to be tuned with the calibration data.
    static let maxTiltDegrees = 5.0
    static let maxLumaCV = 0.15
    static let countdownSeconds = 3
    static let samplingSeconds = 3.0
    static let maxSamples = 30

    /// Until location permission is wired up, the day curve assumes Tokyo and an unknown window direction.
    private let dayModel = DayCurveModel(latitude: 35.68, longitude: 139.77, windowAzimuth: nil)

    var body: some View {
        NavigationStack {
            Form {
                if meter.state == .denied || meter.state == .unavailable {
                    cameraProblemSection
                }
                preparationSection
                liveSection
                measureSection
                if let result {
                    resultSection(result)
                }
                calibrationSection
            }
            .navigationTitle("测光")
            .task { await meter.start() }
            .onDisappear {
                measureTask?.cancel()
                meter.stop()
            }
            .sensoryFeedback(.success, trigger: result?.takenAt) { _, newValue in newValue != nil }
        }
    }

    // MARK: Sections

    private var cameraProblemSection: some View {
        Section {
            if meter.state == .denied {
                Text("测光需要使用前置摄像头。画面只用来计算亮度，不会被保存或上传。")
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    Link("打开设置", destination: url)
                }
            } else {
                Text("这台设备没有可用的前置摄像头。")
            }
        }
    }

    private var preparationSection: some View {
        Section {
            Picker("镜头上盖的是", selection: $diffuser) {
                ForEach(DiffuserKind.allCases, id: \.self) { kind in
                    Text(kind.label).tag(kind)
                }
            }
            StatusRow(
                title: "手机平放、屏幕朝上",
                detail: meter.tiltDegrees.map { String(format: "倾斜 %.0f°", $0) } ?? "读取中",
                isOK: (meter.tiltDegrees ?? 90) < Self.maxTiltDegrees
            )
            if diffuser != .none {
                StatusRow(
                    title: "镜头盖得均匀",
                    detail: meter.latest.map { String(format: "亮度差异 %.0f%%", $0.lumaCV * 100) } ?? "读取中",
                    isOK: (meter.latest?.lumaCV ?? 1) < Self.maxLumaCV
                )
            }
            StatusRow(
                title: "曝光在可测范围内",
                detail: meter.latest == nil ? "读取中" : (meter.latest?.isAtExposureLimit == true ? "太亮或太暗" : "正常"),
                isOK: meter.latest?.isAtExposureLimit == false
            )
        } header: {
            Text("准备")
        } footer: {
            if diffuser == .none {
                Text("没盖漫射材料时，摄像头测的是「看到的东西有多亮」，不是这个位置收到多少光。结果只能当参考。")
            } else {
                Text("把复印纸对折后盖住前置镜头，手机平放在叶片的高度。")
            }
        }
    }

    private var liveSection: some View {
        Section("实时读数（未校准）") {
            if let reading = meter.latest {
                LabeledContent("照度", value: "\(Int(reading.uncalibratedLux.rounded())) lux")
                LabeledContent("ISO", value: String(format: "%.0f", reading.iso))
                LabeledContent("快门", value: Self.shutterText(reading.exposureSeconds))
                LabeledContent("光圈", value: String(format: "f/%.2f", reading.aperture))
            } else {
                Text(meter.state == .running ? "等待相机画面…" : "相机未启动")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var measureSection: some View {
        Section {
            Button {
                measureTask = Task { await runMeasurement() }
            } label: {
                HStack {
                    Spacer()
                    Text(buttonTitle).font(.headline)
                    Spacer()
                }
            }
            .disabled(meter.state != .running || isBusy)
            if let message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
            }
        } footer: {
            Text("点击后有 3 秒倒计时，请退后一步，别让身体挡住光。")
        }
    }

    private func resultSection(_ result: MeasureResult) -> some View {
        Section {
            LabeledContent("照度（未校准）", value: "\(Int(result.lux.rounded())) lux")
            LabeledContent("PPFD（按日光换算）", value: String(format: "%.1f µmol/m²/s", result.ppfd))
            if let range = result.dayRange {
                LabeledContent("全天 DLI 推算", value: "\(LightFormat.range(range)) mol/m²")
                HStack {
                    Text("档位")
                    Spacer()
                    TierBadge(tier: range.tier)
                }
                if range.isNearBoundary {
                    Text("区间跨过了档位边界，换个时间再测一次会更准。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("太阳在地平线附近或已经落山，无法推算全天光照。白天再测一次。")
                    .foregroundStyle(.secondary)
            }
            LabeledContent("采样", value: "\(result.sampleCount) 帧，取中位数")

            TextField("照度计读数（lux，没有可不填）", text: $referenceLuxText)
                .keyboardType(.decimalPad)
            Button("保存校准记录") { saveCalibration(result) }

            TextField("光点名称，例如：客厅东窗", text: $spotName)
            Button("保存为光点") { saveSpot(result) }
                .disabled(spotName.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            Text("结果")
        } footer: {
            Text("全天推算暂时按东京的太阳轨迹、窗户朝向未知计算。")
        }
    }

    private var calibrationSection: some View {
        Section {
            if samples.isEmpty {
                Text("还没有记录").foregroundStyle(.secondary)
            } else {
                ForEach(samples.prefix(10)) { sample in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(sample.takenAt, format: .dateTime.month().day().hour().minute())
                            Text(sample.diffuserRaw).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            Text("\(Int(sample.uncalibratedLux.rounded())) lux")
                            if let k = sample.impliedK {
                                Text(String(format: "k = %.0f", k)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .monospacedDigit()
                    }
                }
                .onDelete { offsets in
                    let shown = Array(samples.prefix(10))
                    for index in offsets { context.delete(shown[index]) }
                }
                ShareLink(
                    item: CalibrationCSV(samples: samples),
                    preview: SharePreview("GreenPress 校准记录")
                ) {
                    Label("导出全部 \(samples.count) 条（CSV）", systemImage: "square.and.arrow.up")
                }
            }
        } header: {
            Text("校准记录")
        } footer: {
            Text("同一位置放照度计对照，CSV 里的 implied_k 就是这台手机配这种漫射材料的校准系数。")
        }
    }

    // MARK: Measurement

    private var isBusy: Bool {
        switch phase {
        case .countdown, .sampling: return true
        case .ready, .finished: return false
        }
    }

    private var buttonTitle: String {
        switch phase {
        case .ready: return "开始测量"
        case .countdown(let remaining): return "\(remaining)…"
        case .sampling(let count): return "测量中（\(count)）"
        case .finished: return "再测一次"
        }
    }

    @MainActor
    private func runMeasurement() async {
        result = nil
        message = nil

        for remaining in stride(from: Self.countdownSeconds, through: 1, by: -1) {
            phase = .countdown(remaining)
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled {
                phase = .ready
                return
            }
        }

        var readings: [LightReading] = []
        var tilts: [Double] = []
        phase = .sampling(0)
        let deadline = Date().addingTimeInterval(Self.samplingSeconds)
        while Date() < deadline, readings.count < Self.maxSamples, !Task.isCancelled {
            if let reading = meter.latest, reading.date != readings.last?.date {
                readings.append(reading)
                if let tilt = meter.tiltDegrees { tilts.append(tilt) }
                phase = .sampling(readings.count)
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        guard !Task.isCancelled else {
            phase = .ready
            return
        }

        if let measured = MeasureResult(readings: readings, tilts: tilts, diffuser: diffuser, takenAt: Date(), dayModel: dayModel) {
            result = measured
            phase = .finished
        } else {
            message = "没有读到相机数据，请确认相机权限后重试。"
            phase = .ready
        }
    }

    private func saveCalibration(_ result: MeasureResult) {
        let reference = Double(referenceLuxText.replacingOccurrences(of: ",", with: "."))
        let sample = CalibrationSample(
            takenAt: result.takenAt,
            deviceModel: DeviceInfo.modelIdentifier,
            diffuser: result.diffuser,
            iso: result.iso,
            exposureSeconds: result.exposureSeconds,
            aperture: result.aperture,
            meanLuma: result.meanLuma,
            lumaCV: result.lumaCV,
            tiltDegrees: result.tiltDegrees,
            sampleCount: result.sampleCount,
            uncalibratedLux: result.lux,
            referenceLux: reference
        )
        context.insert(sample)
        referenceLuxText = ""
        message = reference == nil ? "已保存（没有照度计读数）" : "已保存，含照度计读数"
    }

    private func saveSpot(_ result: MeasureResult) {
        let name = spotName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }

        let spot = Spot(name: name)
        context.insert(spot)

        let measurement = LightMeasurement(
            takenAt: result.takenAt,
            method: result.diffuser == .dedicated ? .precise : .paper,
            diffuser: result.diffuser
        )
        context.insert(measurement)
        measurement.lux = result.lux
        measurement.ppfd = result.ppfd
        measurement.dliLow = result.dayRange?.low
        measurement.dliMid = result.dayRange?.mid
        measurement.dliHigh = result.dayRange?.high
        measurement.tiltDegrees = result.tiltDegrees
        measurement.lumaCV = result.lumaCV
        measurement.spot = spot

        spotName = ""
        message = "已保存为光点「\(name)」，可以在首页看到。"
    }

    static func shutterText(_ seconds: Double) -> String {
        guard seconds > 0 else { return "—" }
        return seconds < 1 ? "1/\(Int((1 / seconds).rounded())) s" : String(format: "%.1f s", seconds)
    }
}

private struct StatusRow: View {
    let title: String
    let detail: String
    let isOK: Bool

    var body: some View {
        HStack {
            Image(systemName: isOK ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isOK ? .green : .secondary)
            Text(title)
            Spacer()
            Text(detail).font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// Median of the readings taken during one sampling window.
struct MeasureResult {
    let takenAt: Date
    let diffuser: DiffuserKind
    let sampleCount: Int
    let iso: Double
    let exposureSeconds: Double
    let aperture: Double
    let meanLuma: Double
    let lumaCV: Double
    let tiltDegrees: Double?
    /// Uncalibrated (k = 250).
    let lux: Double
    let ppfd: Double
    let dayRange: DLIRange?

    init?(readings: [LightReading], tilts: [Double], diffuser: DiffuserKind, takenAt: Date, dayModel: DayCurveModel) {
        guard !readings.isEmpty else { return nil }
        self.takenAt = takenAt
        self.diffuser = diffuser
        self.sampleCount = readings.count
        self.iso = Self.median(readings.map(\.iso))
        self.exposureSeconds = Self.median(readings.map(\.exposureSeconds))
        self.aperture = Self.median(readings.map(\.aperture))
        self.meanLuma = Self.median(readings.map(\.meanLuma))
        self.lumaCV = Self.median(readings.map(\.lumaCV))
        self.tiltDegrees = tilts.isEmpty ? nil : Self.median(tilts)

        let lux = Self.median(readings.map(\.uncalibratedLux))
        let ppfd = LightUnits.ppfd(lux: lux, source: .daylight) ?? 0
        self.lux = lux
        self.ppfd = ppfd
        self.dayRange = dayModel.estimateDay(measuredPPFD: ppfd, at: takenAt).map {
            DLIRange.around($0.dli, relativeUncertainty: diffuser.relativeUncertainty)
        }
    }

    static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let middle = sorted.count / 2
        return sorted.count % 2 == 1 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2
    }
}
