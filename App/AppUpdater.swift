import AppKit
import Foundation
import Sparkle

/// Sparkle behind the app: EdDSA-verified updates from the GitHub releases appcast.
///
/// Sparkle asks on the second launch whether to check automatically (`SUEnableAutomaticChecks`
/// is deliberately absent from Info.plist), so no request leaves the Mac before the user agrees.
/// A build without `SUPublicEDKey` never starts the updater: it could not verify an update.
@MainActor
final class AppUpdater {
    private let controller: SPUStandardUpdaterController?

    init(bundle: Bundle = .main) {
        let key = bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
        controller = key.isEmpty ? nil : SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }

    var automaticallyChecks: Bool {
        controller?.updater.automaticallyChecksForUpdates ?? false
    }

    var canCheck: Bool {
        controller?.updater.canCheckForUpdates ?? false
    }

    func setAutomaticallyChecks(_ enabled: Bool) {
        controller?.updater.automaticallyChecksForUpdates = enabled
    }

    func checkForUpdates() {
        guard let controller else { return }
        NSApp.activate()
        controller.checkForUpdates(nil)
    }
}
