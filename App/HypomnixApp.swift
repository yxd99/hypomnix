import AppKit
import Presentation
import SwiftUI

@main
struct HypomnixApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(environment: environment)
        } label: {
            Image(nsImage: MenuBarGlyph.image())
        }
        .menuBarExtraStyle(.window)

        Settings {
            // Settings panes arrive in Phase 8.
            Text("Settings")
                .frame(width: 420, height: 240)
        }
    }
}

private struct MenuContent: View {
    let environment: AppEnvironment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        HistoryMenuView(
            model: environment.history,
            onOpenSettings: {
                NSApp.activate()
                openSettings()
            },
            onClose: { dismiss() }
        )
    }
}
