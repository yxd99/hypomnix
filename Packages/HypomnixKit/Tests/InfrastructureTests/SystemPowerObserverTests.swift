import AppKit
import Testing
@testable import Infrastructure

@MainActor
@Suite("SystemPowerObserver")
struct SystemPowerObserverTests {
    @Test("Sleep, screen sleep and session switch suspend; wake events resume", arguments: [
        (NSWorkspace.willSleepNotification, "suspend"),
        (NSWorkspace.screensDidSleepNotification, "suspend"),
        (NSWorkspace.sessionDidResignActiveNotification, "suspend"),
        (NSWorkspace.didWakeNotification, "resume"),
        (NSWorkspace.screensDidWakeNotification, "resume"),
        (NSWorkspace.sessionDidBecomeActiveNotification, "resume"),
    ])
    func routes(name: Notification.Name, expected: String) {
        let center = NotificationCenter()
        var calls: [String] = []
        let observer = SystemPowerObserver(
            center: center,
            suspend: { calls.append("suspend") },
            resume: { calls.append("resume") }
        )

        center.post(name: name, object: nil)

        #expect(calls == [expected])
        withExtendedLifetime(observer) {}
    }

    @Test("Idle time is a non-negative number")
    func idleTime() {
        #expect(SystemActivity().idleSeconds >= 0)
    }
}
