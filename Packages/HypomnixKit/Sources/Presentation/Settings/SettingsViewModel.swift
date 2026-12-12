public import Application
public import Foundation
public import Observation

/// What the Settings window asks of the app.
@MainActor
public protocol SettingsActions: AnyObject {
    /// Applies preferences to the running app and saves them.
    func apply(_ preferences: Preferences)
    func setLaunchAtLogin(_ enabled: Bool) throws
    func requestNotificationPermission() async -> Bool
    func clearTemporaries() async
    func deleteAllKept() async throws
    /// Turns the updater's scheduled checks on or off.
    func setAutomaticUpdateChecks(_ enabled: Bool)
    /// Checks for an update now and shows the updater's own progress window.
    func checkForUpdates()
}

/// Clipboard access as macOS reports it.
public enum ClipboardAccessStatus: Equatable, Sendable {
    case allowed, asks, denied, systemDefault

    public var label: String {
        switch self {
        case .allowed: "Allowed"
        case .asks: "Asks each time"
        case .denied: "Denied"
        case .systemDefault: "System default"
        }
    }
}

@MainActor
@Observable
public final class SettingsViewModel {
    public var preferences: Preferences {
        didSet { if preferences != oldValue { actions.apply(preferences) } }
    }

    public private(set) var launchAtLogin: Bool
    public private(set) var launchAtLoginError: String?
    public private(set) var notificationsDenied = false
    public private(set) var keptCount = 0
    public private(set) var temporaryCount = 0
    public private(set) var automaticUpdateChecks = false
    public private(set) var canCheckForUpdates = false
    public var clipboardAccess: ClipboardAccessStatus = .systemDefault
    public var storageLocation: URL?
    public var version = ""
    public var build = ""

    private let actions: any SettingsActions

    public init(preferences: Preferences, launchAtLogin: Bool, actions: any SettingsActions) {
        self.preferences = preferences
        self.launchAtLogin = launchAtLogin
        self.actions = actions
    }

    public var freeCount: Int {
        max(0, preferences.historyCapacity.value - keptCount - temporaryCount)
    }

    public var usageText: String {
        "\(keptCount) kept · \(temporaryCount) temporary · \(freeCount) free"
    }

    public func updateCounts(kept: Int, temporary: Int) {
        keptCount = kept
        temporaryCount = temporary
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try actions.setLaunchAtLogin(enabled)
            launchAtLogin = enabled
            launchAtLoginError = nil
        } catch {
            launchAtLoginError = "macOS did not accept the change. "
                + "You can manage it in System Settings › General › Login Items."
        }
    }

    /// Reads the updater's state, which it may change on its own (the second-launch prompt).
    public func refreshUpdates(automaticChecks: Bool, canCheck: Bool) {
        automaticUpdateChecks = automaticChecks
        canCheckForUpdates = canCheck
    }

    public func setAutomaticUpdateChecks(_ enabled: Bool) {
        actions.setAutomaticUpdateChecks(enabled)
        automaticUpdateChecks = enabled
    }

    public func checkForUpdates() {
        guard canCheckForUpdates else { return }
        actions.checkForUpdates()
    }

    public func setNotifications(_ enabled: Bool) async {
        guard enabled else {
            preferences.notifications = false
            return
        }
        let granted = await actions.requestNotificationPermission()
        notificationsDenied = !granted
        preferences.notifications = granted
    }

    public func clearTemporaries() async {
        await actions.clearTemporaries()
    }

    public func deleteAllKept() async throws {
        try await actions.deleteAllKept()
    }
}
