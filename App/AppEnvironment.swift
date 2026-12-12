import Application
import Infrastructure
import Observation
import os

/// Composition root: builds the long-lived services once, restores kept items, then starts capture.
@MainActor
@Observable
final class AppEnvironment {
    let store: HistoryStore
    private(set) var itemCount = 0
    /// False when encrypted storage could not be opened: kept items then live in memory only.
    private(set) var isPersistenceAvailable: Bool
    private(set) var unreadableKeptCount = 0

    @ObservationIgnored private let monitor: ClipboardMonitor
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var powerObserver: SystemPowerObserver?
    @ObservationIgnored private let logger = Logger(subsystem: "app.hypomnix", category: "storage")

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

        let monitor = ClipboardMonitor(pasteboard: SystemPasteboard(), store: store, activity: SystemActivity())
        self.monitor = monitor
        powerObserver = SystemPowerObserver(suspend: { monitor.stop() }, resume: { monitor.start() })

        tasks.append(Task { [weak self] in
            // Restore before capturing, so a fresh copy never races with a kept duplicate.
            do {
                let summary = try await store.restore()
                self?.unreadableKeptCount = summary.unreadable
                self?.logger.info("restored kept=\(summary.restored) unreadable=\(summary.unreadable)")
            } catch {
                self?.logger.error("restore failed")
            }
            monitor.start()
        })
        tasks.append(Task { [weak self] in
            for await snapshot in await store.changes() {
                self?.itemCount = snapshot.items.count
            }
        })
    }
}
