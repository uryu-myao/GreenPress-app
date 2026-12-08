import SwiftUI
import SwiftData

@main
struct GreenPressApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [
            Spot.self,
            LightMeasurement.self,
            UserPlant.self,
            CareEvent.self,
            MoveRecord.self,
            GrowthPhoto.self,
            CalibrationSample.self
        ])
    }
}
