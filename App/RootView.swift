import SwiftUI

enum AppTab: Hashable {
    case spots
    case measure
    case plants
}

struct RootView: View {
    @State private var selectedTab: AppTab = .spots

    var body: some View {
        TabView(selection: $selectedTab) {
            SpotsHomeView(selectedTab: $selectedTab)
                .tabItem { Label("光点", systemImage: "sun.max") }
                .tag(AppTab.spots)

            MeasureDemoView()
                .tabItem { Label("测光", systemImage: "camera.metering.center.weighted") }
                .tag(AppTab.measure)

            PlantLibraryView()
                .tabItem { Label("植物", systemImage: "leaf") }
                .tag(AppTab.plants)
        }
    }
}
