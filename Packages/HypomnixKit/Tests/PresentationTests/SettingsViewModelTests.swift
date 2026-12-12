import Application
import Domain
import Foundation
import Testing
@testable import Presentation

@MainActor
private final class SpySettingsActions: SettingsActions {
    var applied: [Preferences] = []
    var launchAtLogin = false
    var launchError = false
    var notificationsGranted = true
    var cleared = 0
    var deletedAll = 0
    var automaticUpdateChecks: [Bool] = []
    var updateChecks = 0

    func apply(_ preferences: Preferences) { applied.append(preferences) }
    func setLaunchAtLogin(_ enabled: Bool) throws {
        if launchError { throw CocoaError(.featureUnsupported) }
        launchAtLogin = enabled
    }

    func requestNotificationPermission() async -> Bool { notificationsGranted }
    func clearTemporaries() async { cleared += 1 }
    func deleteAllKept() async throws { deletedAll += 1 }
    func setAutomaticUpdateChecks(_ enabled: Bool) { automaticUpdateChecks.append(enabled) }
    func checkForUpdates() { updateChecks += 1 }
}

@MainActor
@Suite("Settings view model")
struct SettingsViewModelTests {
    private func model(_ actions: SpySettingsActions, preferences: Preferences = Preferences()) -> SettingsViewModel {
        SettingsViewModel(preferences: preferences, launchAtLogin: false, actions: actions)
    }

    @Test("Every preference change is applied and saved")
    func applies() {
        let actions = SpySettingsActions()
        let model = model(actions)
        model.preferences.captureFiles = true
        model.preferences.capacity = 30
        #expect(actions.applied.last?.captureFiles == true)
        #expect(actions.applied.last?.capacity == 30)
    }

    @Test("Usage reads kept, temporary and free places")
    func usage() {
        let model = model(SpySettingsActions())
        model.updateCounts(kept: 5, temporary: 14)
        #expect(model.usageText == "5 kept · 14 temporary · 6 free")
    }

    @Test("Kept items over capacity show zero free places")
    func usageOver() {
        let model = model(SpySettingsActions(), preferences: Preferences(capacity: 5))
        model.updateCounts(kept: 7, temporary: 0)
        #expect(model.usageText == "7 kept · 0 temporary · 0 free")
    }

    @Test("Turning notifications on asks for permission and stays off when denied")
    func notificationsDenied() async {
        let actions = SpySettingsActions()
        actions.notificationsGranted = false
        let model = model(actions)
        await model.setNotifications(true)
        #expect(!model.preferences.notifications)
        #expect(model.notificationsDenied)
    }

    @Test("Launch at login reflects the system result; a failure leaves it off with a message")
    func launchAtLogin() {
        let actions = SpySettingsActions()
        let model = model(actions)
        model.setLaunchAtLogin(true)
        #expect(model.launchAtLogin && actions.launchAtLogin)
        actions.launchError = true
        model.setLaunchAtLogin(false)
        #expect(model.launchAtLogin)
        #expect(model.launchAtLoginError != nil)
    }

    @Test("The automatic update toggle reaches the updater and the model")
    func automaticUpdates() {
        let actions = SpySettingsActions()
        let model = model(actions)
        #expect(!model.automaticUpdateChecks)
        model.setAutomaticUpdateChecks(true)
        #expect(model.automaticUpdateChecks)
        #expect(actions.automaticUpdateChecks == [true])
        model.refreshUpdates(automaticChecks: false, canCheck: true)
        #expect(!model.automaticUpdateChecks)
        #expect(actions.automaticUpdateChecks == [true])
    }

    @Test("Check for updates runs only when the updater can check")
    func checkForUpdates() {
        let actions = SpySettingsActions()
        let model = model(actions)
        model.checkForUpdates()
        #expect(actions.updateChecks == 0)
        model.refreshUpdates(automaticChecks: false, canCheck: true)
        model.checkForUpdates()
        #expect(actions.updateChecks == 1)
    }
}
