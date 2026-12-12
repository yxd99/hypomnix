import Application
import Infrastructure
import Observation

/// Composition root: builds the long-lived services once and starts capture.
@MainActor
@Observable
final class AppEnvironment {
    let store = HistoryStore()
    private(set) var itemCount = 0

    @ObservationIgnored private let monitor: ClipboardMonitor
    @ObservationIgnored private var observation: Task<Void, Never>?
    @ObservationIgnored private var powerObserver: SystemPowerObserver?

    init() {
        let monitor = ClipboardMonitor(pasteboard: SystemPasteboard(), store: store, activity: SystemActivity())
        self.monitor = monitor
        monitor.start()
        powerObserver = SystemPowerObserver(suspend: { monitor.stop() }, resume: { monitor.start() })
        observation = Task { [weak self, store] in
            for await snapshot in await store.changes() {
                self?.itemCount = snapshot.items.count
            }
        }
    }
}
