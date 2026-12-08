import AVFoundation
import CoreMotion
import Foundation
import Observation
import LightKit

/// One frame's worth of exposure data from the front camera.
struct LightReading: Equatable {
    var date: Date
    var iso: Double
    var exposureSeconds: Double
    var aperture: Double
    var meanLuma: Double
    var lumaCV: Double
    var isAtExposureLimit: Bool

    /// Lux with the default calibration constant (k = 250). Not trustworthy until calibrated.
    var uncalibratedLux: Double {
        ExposureMeter.lux(aperture: aperture, exposureSeconds: exposureSeconds, iso: iso, meanLuma: meanLuma)
    }
}

/// Reads exposure settings from the front camera and tilt from the motion sensors.
/// Frames are never stored: only the mean and spread of the brightness are kept.
@Observable
final class LightMeterService: NSObject {
    enum State: Equatable {
        case idle
        case running
        case denied
        case unavailable
    }

    private(set) var state: State = .idle
    private(set) var latest: LightReading?
    /// Angle between the screen normal and straight up, in degrees. 0 = lying flat, screen up.
    private(set) var tiltDegrees: Double?

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.uryu.greenpress.lightmeter")
    private let motion = CMMotionManager()
    // The properties below are only touched on `queue`.
    @ObservationIgnored private var device: AVCaptureDevice?
    @ObservationIgnored private var isConfigured = false
    @ObservationIgnored private var lastFrameTime: CFAbsoluteTime = 0

    static let frameInterval: CFAbsoluteTime = 0.1

    @MainActor
    func start() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                state = .denied
                return
            }
        default:
            state = .denied
            return
        }

        startMotion()
        queue.async { [weak self] in
            guard let self else { return }
            if !self.isConfigured {
                self.isConfigured = self.configureSession()
            }
            guard self.isConfigured else {
                DispatchQueue.main.async { self.state = .unavailable }
                return
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            DispatchQueue.main.async { self.state = .running }
        }
    }

    @MainActor
    func stop() {
        motion.stopDeviceMotionUpdates()
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            DispatchQueue.main.async {
                self.state = .idle
                self.latest = nil
            }
        }
    }

    private func startMotion() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let gravity = data?.gravity else { return }
            // Lying flat with the screen up, gravity points out of the back: z = -1.
            let cosine = max(-1, min(1, -gravity.z))
            self?.tiltDegrees = acos(cosine) * 180 / .pi
        }
    }

    private func configureSession() -> Bool {
        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let input = try? AVCaptureDeviceInput(device: camera)
        else { return false }

        session.beginConfiguration()
        session.sessionPreset = .low
        guard session.canAddInput(input) else {
            session.commitConfiguration()
            return false
        }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            return false
        }
        session.addOutput(output)
        session.commitConfiguration()

        if (try? camera.lockForConfiguration()) != nil {
            if camera.isExposureModeSupported(.continuousAutoExposure) {
                camera.exposureMode = .continuousAutoExposure
            }
            camera.unlockForConfiguration()
        }
        device = camera
        return true
    }
}

extension LightMeterService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = CFAbsoluteTimeGetCurrent()
        guard
            now - lastFrameTime >= Self.frameInterval,
            let device,
            let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }
        lastFrameTime = now

        let stats = LumaStats(pixelBuffer: pixelBuffer)
        let format = device.activeFormat
        let iso = device.iso
        let exposure = device.exposureDuration.seconds
        let tooDark = iso >= format.maxISO * 0.98
            && exposure >= format.maxExposureDuration.seconds * 0.98
        let tooBright = iso <= format.minISO * 1.02
            && exposure <= format.minExposureDuration.seconds * 1.02
        let saturated = stats.mean > 0.95

        let reading = LightReading(
            date: Date(),
            iso: Double(iso),
            exposureSeconds: exposure,
            aperture: Double(device.lensAperture),
            meanLuma: stats.mean,
            lumaCV: stats.coefficientOfVariation,
            isAtExposureLimit: tooDark || tooBright || saturated
        )
        DispatchQueue.main.async { [weak self] in
            self?.latest = reading
        }
    }
}

/// Mean and coefficient of variation of the luma plane, sampled on a grid.
/// A high variation means the diffuser is not covering the lens evenly.
struct LumaStats {
    let mean: Double
    let coefficientOfVariation: Double

    init(pixelBuffer: CVPixelBuffer, step: Int = 8) {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else {
            mean = 0
            coefficientOfVariation = 0
            return
        }
        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let bytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        let pixels = base.assumingMemoryBound(to: UInt8.self)

        var sum = 0.0
        var sumOfSquares = 0.0
        var count = 0.0
        for y in stride(from: 0, to: height, by: step) {
            let row = y * bytesPerRow
            for x in stride(from: 0, to: width, by: step) {
                let value = Double(pixels[row + x]) / 255
                sum += value
                sumOfSquares += value * value
                count += 1
            }
        }

        let average = count > 0 ? sum / count : 0
        let variance = count > 0 ? max(0, sumOfSquares / count - average * average) : 0
        mean = average
        coefficientOfVariation = average > 0 ? variance.squareRoot() / average : 0
    }
}
