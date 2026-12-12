import Application
import Domain
import Foundation
import Infrastructure
import Observation
import os
import Presentation

/// Composition root: builds the long-lived services once, restores kept items, then starts capture.
@MainActor
@Observable
final class AppEnvironment {
    let store: HistoryStore
    let history: HistoryViewModel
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
        history = HistoryViewModel(actions: AppActions(store: store, monitor: monitor), formatter: .live)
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
        tasks.append(Task { [weak self, history] in
            var payloads: [UUID: CapturedClip] = [:]
            for await snapshot in await store.changes() {
                // Payloads never change for an id, so only new entries are fetched.
                let ids = Set(snapshot.items.map(\.id))
                payloads = payloads.filter { ids.contains($0.key) }
                for item in snapshot.items where payloads[item.id] == nil {
                    payloads[item.id] = await store.payload(for: item.id)
                }
                guard self != nil else { return }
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
