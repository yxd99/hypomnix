import SwiftUI

@main
struct HypomnixApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        MenuBarExtra("Hypomnix", systemImage: "rectangle") {
            // Placeholder until the approved menu design is built (Phase 7).
            Text("\(environment.itemCount) items in memory")
                .padding()
        }
        .menuBarExtraStyle(.window)
    }
}
