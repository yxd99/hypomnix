import AppKit
import Application
import Domain
import Foundation
import Infrastructure
import Observation
import os
import Presentation
import ServiceManagement
import UserNotifications

/// Composition root: builds the long-lived services once, restores kept items, then starts capture.
@MainActor
@Observable
final class AppEnvironment {
    let store: HistoryStore
    let history: HistoryViewModel
    let settings: SettingsViewModel
    /// False when encrypted storage could not be opened: kept items then live in memory only.
    private(set) var isPersistenceAvailable: Bool
    private(set) var unreadableKeptCount = 0

    @ObservationIgnored private let monitor: ClipboardMonitor
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var powerObserver: SystemPowerObserver?
    @ObservationIgnored private let logger = Logger(subsystem: "dev.yesidhernandez.Hypomnix", category: "storage")
    @ObservationIgnored private let preferencesStore = UserDefaultsPreferences()
    @ObservationIgnored private let pasteboard = SystemPasteboard()
    @ObservationIgnored private var wasFullOfKept = false
    @ObservationIgnored private let updater = AppUpdater()

    init() {
        let repository: SQLiteKeptRepository?
        do {
            let (opened, backend) = try SQLiteKeptRepository.makeDefault()
            repository = opened
            logger.info("kept storage open, keychain=\(backend.rawValue, privacy: .public)")
        } catch {
            repository = nil
            logger.error("kept storage unavailable: \(String(describing: type(of: error)), privacy: .public)")
        }
        isPersistenceAvailable = repository != nil
        let store = HistoryStore(repository: repository)
        self.store = store

        let preferences = preferencesStore.load()
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            store: store,
            policy: preferences.capturePolicy,
            activity: SystemActivity()
        )
        self.monitor = monitor
        history = HistoryViewModel(actions: AppActions(store: store, monitor: monitor), formatter: .live)
        let settingsActions = AppSettingsActions(store: store, updater: updater)
        settings = SettingsViewModel(
            preferences: preferences,
            launchAtLogin: SMAppService.mainApp.status == .enabled,
            actions: settingsActions
        )
        settings.storageLocation = try? SQLiteKeptRepository.defaultDirectory()
            .appendingPathComponent(SQLiteKeptRepository.fileName)
        settings.version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        settings.build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        settingsActions.onApply = { [weak self] in self?.apply($0) }
        applyAppearance(preferences.appearance)
        refreshClipboardAccess()
        refreshUpdates()
        powerObserver = SystemPowerObserver(suspend: { monitor.stop() }, resume: { monitor.start() })

        startTasks(preferences: preferences)
    }
}

extension AppEnvironment {
    /// Restores kept items, then starts capture; feeds the popover and Settings from store changes.
    private func startTasks(preferences: Preferences) {
        let store = store
        let monitor = monitor
        tasks.append(Task { [weak self] in
            // Restore before capturing, so a fresh copy never races with a kept duplicate.
            await store.setCapacity(preferences.historyCapacity)
            do {
                let summary = try await store.restore()
                self?.unreadableKeptCount = summary.unreadable
                self?.logger.info("restored kept=\(summary.restored) unreadable=\(summary.unreadable)")
            } catch {
                self?.logger.error("restore failed")
            }
            await self?.notifyMissingKeptFiles()
            monitor.start()
        })
        tasks.append(Task { [weak self, history, settings] in
            var payloads: [UUID: CapturedClip] = [:]
            for await snapshot in await store.changes() {
                // Payloads never change for an id, so only new entries are fetched.
                let ids = Set(snapshot.items.map(\.id))
                payloads = payloads.filter { ids.contains($0.key) }
                for item in snapshot.items where payloads[item.id] == nil {
                    payloads[item.id] = await store.payload(for: item.id)
                }
                guard let self else { return }
                let kept = snapshot.items.count(where: \.isKept)
                settings.updateCounts(kept: kept, temporary: snapshot.items.count - kept)
                if snapshot.isFullOfKept, !wasFullOfKept { notify(
                    "No room on the table",
                    "Every place holds a kept item, so new copies are not being remembered."
                ) }
                wasFullOfKept = snapshot.isFullOfKept
                history.apply(
                    items: snapshot.items,
                    payloads: payloads,
                    capacity: snapshot.capacity.value,
                    isFullOfKept: snapshot.isFullOfKept
                )
            }
        })
    }
}

extension AppEnvironment {
    /// Applies Settings changes to the running app and saves them. Preferences hold no clipboard content.
    func apply(_ preferences: Preferences) {
        preferencesStore.save(preferences)
        monitor.policy = preferences.capturePolicy
        applyAppearance(preferences.appearance)
        let capacity = preferences.historyCapacity
        Task { await store.setCapacity(capacity) }
    }

    func refreshUpdates() {
        settings.refreshUpdates(automaticChecks: updater.automaticallyChecks, canCheck: updater.canCheck)
    }

    func refreshClipboardAccess() {
        settings.clipboardAccess = switch pasteboard.access {
        case .alwaysAllow: .allowed
        case .ask: .asks
        case .alwaysDeny: .denied
        case .systemDefault: .systemDefault
        }
    }

    func showStorageInFinder() {
        guard let location = settings.storageLocation else { return }
        NSWorkspace.shared.activateFileViewerSelecting([location])
    }

    func openNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        else { return }
        NSWorkspace.shared.open(url)
    }

    private func applyAppearance(_ appearance: Preferences.Appearance) {
        NSApp?.appearance = switch appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    /// Counts kept file items whose files are gone. Only the count is reported, never a name or path.
    private func notifyMissingKeptFiles() async {
        var missing = 0
        for item in await store.items where item.isKept && item.kind == .fileReference {
            let urls = await store.payload(for: item.id)?.fileURLs ?? []
            if urls.contains(where: { !FileManager.default.fileExists(atPath: $0.path) }) { missing += 1 }
        }
        guard missing > 0 else { return }
        notify(
            "Kept file moved or deleted",
            missing == 1
                ? "1 kept file is no longer where it was."
                : "\(missing) kept files are no longer where they were."
        )
    }

    /// Posts a local notification when the user turned notifications on. Never includes clipboard content.
    private func notify(_ title: String, _ body: String) {
        guard settings.preferences.notifications else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

/// Bridges Settings commands to the store and the system.
@MainActor
final class AppSettingsActions: SettingsActions {
    private let store: HistoryStore
    private let updater: AppUpdater
    var onApply: ((Preferences) -> Void)?

    init(store: HistoryStore, updater: AppUpdater) {
        self.store = store
        self.updater = updater
    }

    func apply(_ preferences: Preferences) {
        onApply?(preferences)
    }

    func setLaunchAtLogin(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    func requestNotificationPermission() async -> Bool {
        await (try? UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) ?? false
    }

    func clearTemporaries() async {
        await store.clearTemporaries()
    }

    func deleteAllKept() async throws {
        try await store.deleteAllKept()
    }

    func setAutomaticUpdateChecks(_ enabled: Bool) {
        updater.setAutomaticallyChecks(enabled)
    }

    func checkForUpdates() {
        updater.checkForUpdates()
    }
}

/// Bridges popover commands to the store and the pasteboard.
@MainActor
final class AppActions: HistoryActions {
    private let store: HistoryStore
    private let monitor: ClipboardMonitor

    init(store: HistoryStore, monitor: ClipboardMonitor) {
        self.store = store
        self.monitor = monitor
    }

    func copy(_ id: UUID) async throws {
        try await monitor.copy(id)
    }

    func keep(_ id: UUID) async throws -> AccessionNumber {
        try await store.keep(id)
    }

    func release(_ id: UUID) async throws {
        try await store.release(id)
    }

    func delete(_ id: UUID) async throws {
        try await store.remove(id)
    }
}
