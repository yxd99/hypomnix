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
            SettingsView(
                model: environment.settings,
                history: environment.history,
                onShowInFinder: { environment.showStorageInFinder() },
                onOpenNotificationSettings: { environment.openNotificationSettings() }
            )
            .onAppear {
                environment.refreshClipboardAccess()
                environment.refreshUpdates()
            }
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
