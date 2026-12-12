import Domain
import Foundation
import Testing
@testable import Application

@MainActor
private final class FakePasteboard: PasteboardPort {
    var changeCount = 0
    var current: [[String: Data]] = []
    var reads = 0

    func set(_ items: [[String: Data]]) {
        changeCount += 1
        current = items
    }

    func readSnapshot() -> PasteboardSnapshot {
        reads += 1
        return PasteboardSnapshot(changeCount: changeCount, items: current.map(PasteboardItemSnapshot.init))
    }

    func write(_ items: [[String: Data]]) -> Int {
        set(items)
        return changeCount
    }
}

private func text(_ value: String) -> [String: Data] {
    [PasteboardType.plainText: Data(value.utf8)]
}

@MainActor
@Suite("ClipboardMonitor")
struct ClipboardMonitorTests {
    private let pasteboard = FakePasteboard()
    let store = HistoryStore()

    func makeMonitor(policy: CapturePolicy = CapturePolicy()) -> ClipboardMonitor {
        ClipboardMonitor(pasteboard: pasteboard, store: store, policy: policy)
    }

    @Test("Content already on the pasteboard at launch is not captured")
    func ignoresLaunchContent() async {
        pasteboard.set([text("before launch")])
        let monitor = makeMonitor()
        await monitor.poll()
        #expect(await store.items.isEmpty)
    }

    @Test("A new copy is captured once")
    func capturesNewCopy() async {
        let monitor = makeMonitor()
        pasteboard.set([text("hello")])
        await monitor.poll()
        await monitor.poll()
        #expect(await store.items.count == 1)
    }

    @Test("Contents are read only when the change count moved")
    func readsOnlyOnChange() async {
        let monitor = makeMonitor()
        await monitor.poll()
        await monitor.poll()
        #expect(pasteboard.reads == 0)
    }

    @Test("Evita capturar cambios originados por la propia aplicación.")
    func recopyIsNotCaptured() async throws {
        let monitor = makeMonitor()
        pasteboard.set([text("one")])
        await monitor.poll()
        pasteboard.set([text("two")])
        await monitor.poll()
        let oldest = try #require(await store.items.last)

        try await monitor.copy(oldest.id)
        await monitor.poll()

        #expect(await store.items.count == 2)
        #expect(await store.items.first?.id == oldest.id)
        #expect(pasteboard.current.first?[PasteboardType.hypomnixOrigin] != nil)
        #expect(pasteboard.current.first?[PasteboardType.plainText] == Data("one".utf8))
    }

    @Test("Re-copying several files writes every file, one pasteboard item each")
    func recopyWritesEveryFile() async throws {
        let monitor = makeMonitor(policy: CapturePolicy(captureFiles: true))
        let urls = ["file:///tmp/a.txt", "file:///tmp/b.txt"]
        pasteboard.set(urls.map { [PasteboardType.fileURL: Data($0.utf8)] })
        await monitor.poll()
        let id = try #require(await store.items.first?.id)

        try await monitor.copy(id)

        #expect(pasteboard.current.compactMap { $0[PasteboardType.fileURL] } == urls.map { Data($0.utf8) })
        #expect(pasteboard.current.first?[PasteboardType.hypomnixOrigin] != nil)
        await monitor.poll()
        #expect(await store.items.count == 1)
    }

    @Test("Re-copy of a missing item fails")
    func copyMissing() async {
        let monitor = makeMonitor()
        await #expect(throws: CopyError.notFound) { try await monitor.copy(UUID()) }
    }

    @Test("Concealed content from password managers is never stored")
    func concealedSkipped() async {
        let monitor = makeMonitor()
        pasteboard.set([text("hunter2").merging([PasteboardType.concealed: Data()]) { $1 }])
        await monitor.poll()
        #expect(await store.items.isEmpty)
        #expect(await store.payloadCount == 0)
    }

    @Test("Policy changes apply to the next copy")
    func policyChange() async {
        let monitor = makeMonitor()
        monitor.policy = CapturePolicy(captureText: false)
        pasteboard.set([text("ignored")])
        await monitor.poll()
        #expect(await store.items.isEmpty)
    }
}

@MainActor
@Suite("ClipboardMonitor lifecycle")
struct ClipboardMonitorLifecycleTests {
    @Test("Start and stop are idempotent and report running state")
    func startStop() {
        let monitor = ClipboardMonitor(pasteboard: StubPasteboard(), store: HistoryStore())
        #expect(!monitor.isRunning)
        monitor.start()
        monitor.start()
        #expect(monitor.isRunning)
        monitor.stop()
        monitor.stop()
        #expect(!monitor.isRunning)
    }
}

@MainActor
private final class StubPasteboard: PasteboardPort {
    let changeCount = 0
    func readSnapshot() -> PasteboardSnapshot { PasteboardSnapshot(changeCount: 0, items: []) }
    func write(_: [[String: Data]]) -> Int { 0 }
}
