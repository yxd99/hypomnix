public import Foundation
internal import os

/// The system pasteboard as seen by the application layer.
@MainActor
public protocol PasteboardPort: AnyObject {
    var changeCount: Int { get }
    func readSnapshot() -> PasteboardSnapshot
    /// Replaces the pasteboard contents with these items and returns the new change count.
    func write(_ items: [[String: Data]]) -> Int
}

public enum CopyError: Error, Hashable, Sendable {
    case notFound
}

/// Watches the pasteboard and feeds new copies into the history.
/// Logs carry kinds and reasons only, never copied content.
@MainActor
public final class ClipboardMonitor {
    public var policy: CapturePolicy

    private let pasteboard: any PasteboardPort
    private let store: HistoryStore
    private let activity: (any UserActivityPort)?
    private let pollingPolicy: PollingPolicy
    private var lastChangeCount: Int
    private var ownChangeCount: Int?
    private var pollTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "dev.yesidhernandez.Hypomnix", category: "capture")

    public init(
        pasteboard: any PasteboardPort,
        store: HistoryStore,
        policy: CapturePolicy = CapturePolicy(),
        activity: (any UserActivityPort)? = nil,
        pollingPolicy: PollingPolicy = PollingPolicy()
    ) {
        self.pasteboard = pasteboard
        self.store = store
        self.policy = policy
        self.activity = activity
        self.pollingPolicy = pollingPolicy
        // Whatever is on the pasteboard at launch was copied before Hypomnix ran: leave it alone.
        lastChangeCount = pasteboard.changeCount
    }

    public var isRunning: Bool { pollTask != nil }

    /// Starts polling, checking once immediately. Call again after `stop()` to resume
    /// (for example when the screens wake).
    public func start() {
        guard pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let schedule = await self?.pollOnce() else { return }
                try? await Task.sleep(for: schedule.interval, tolerance: schedule.tolerance)
            }
        }
    }

    private func pollOnce() async -> PollSchedule {
        await poll()
        return pollingPolicy.schedule(idleSeconds: activity?.idleSeconds ?? 0)
    }

    public func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// Checks the change count and captures the pasteboard only when it moved.
    public func poll() async {
        let changeCount = pasteboard.changeCount
        guard changeCount != lastChangeCount else { return }
        lastChangeCount = changeCount
        if changeCount == ownChangeCount {
            logger.debug("skip: own write")
            return
        }

        switch ClipExtractor.extract(pasteboard.readSnapshot(), policy: policy) {
        case let .capture(clip):
            await store.capture(clip)
            logger.debug("captured kind=\(clip.kind.rawValue, privacy: .public)")
        case let .skip(reason):
            logger.debug("skip: \(String(describing: reason), privacy: .public)")
        }
    }

    /// Writes an entry back to the pasteboard, tagged so it is not captured again.
    public func copy(_ id: UUID) async throws(CopyError) {
        guard let clip = await store.payload(for: id) else { throw .notFound }
        // Several files go back as one item each, the way Finder writes them.
        var items = if clip.kind == .fileReference, clip.fileURLs.count > 1 {
            clip.fileURLs.map { [PasteboardType.fileURL: Data($0.absoluteString.utf8)] }
        } else {
            [clip.representations]
        }
        items[0][PasteboardType.hypomnixOrigin] = Data()
        ownChangeCount = pasteboard.write(items)
        // What is on the pasteboard is the current item: show it at the top.
        try? await store.promote(id)
    }
}
