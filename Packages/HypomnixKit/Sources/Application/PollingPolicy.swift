/// How often to check the pasteboard's change count, and how much the system may delay a check.
public struct PollSchedule: Equatable, Sendable {
    public let interval: Duration
    public let tolerance: Duration
}

/// macOS has no public pasteboard-change notification, so Hypomnix polls `changeCount`.
/// Copies come from user input, so polling slows down when there is none.
public struct PollingPolicy: Sendable {
    public var active = PollSchedule(interval: .milliseconds(500), tolerance: .milliseconds(250))
    public var idle = PollSchedule(interval: .seconds(2), tolerance: .seconds(1))
    public var idleThreshold: Double = 60

    public init() {}

    public func schedule(idleSeconds: Double) -> PollSchedule {
        idleSeconds >= idleThreshold ? idle : active
    }
}

/// Seconds since the user last pressed a key, clicked or moved the pointer.
@MainActor
public protocol UserActivityPort: AnyObject {
    var idleSeconds: Double { get }
}
