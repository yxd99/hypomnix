import SwiftUI

/// App shell. The real menu bar experience is built in Phase 7 from design/proposal.html.
@main
struct HypomnixApp: App {
    var body: some Scene {
        MenuBarExtra("Hypomnix", systemImage: "rectangle") {
            Text("Hypomnix")
                .padding()
        }
        .menuBarExtraStyle(.window)
    }
}
