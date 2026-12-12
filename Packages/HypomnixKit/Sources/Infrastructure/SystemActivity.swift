public import AppKit
public import Application
internal import CoreGraphics

/// Reads system-wide idle time. Needs no Accessibility or Input Monitoring permission:
/// it reports only how long ago the last input happened, never what it was.
@MainActor
public final class SystemActivity: UserActivityPort {
    public init() {}

    public var idleSeconds: Double {
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }
}

/// Calls `suspend` when nobody can be copying (system sleep, screens asleep, session switched away)
/// and `resume` when that ends.
@MainActor
public final class SystemPowerObserver {
    private var tokens: [any NSObjectProtocol] = []
    private let center: NotificationCenter

    public init(
        center: NotificationCenter = NSWorkspace.shared.notificationCenter,
        suspend: @escaping @MainActor () -> Void,
        resume: @escaping @MainActor () -> Void
    ) {
        self.center = center
        let suspendOn: [Notification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification,
        ]
        let resumeOn: [Notification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification,
        ]
        tokens = suspendOn.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { suspend() }
            }
        } + resumeOn.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { resume() }
            }
        }
    }

    isolated deinit {
        for token in tokens {
            center.removeObserver(token)
        }
    }
}
