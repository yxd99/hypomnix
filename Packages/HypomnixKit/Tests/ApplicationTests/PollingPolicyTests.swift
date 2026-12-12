import Testing
@testable import Application

@Suite("PollingPolicy")
struct PollingPolicyTests {
    let policy = PollingPolicy()

    @Test("While the user is active, poll every 0.5 s with tolerance")
    func active() {
        let schedule = policy.schedule(idleSeconds: 3)
        #expect(schedule == PollSchedule(interval: .milliseconds(500), tolerance: .milliseconds(250)))
    }

    @Test("After 60 s without input, poll every 2 s")
    func idle() {
        #expect(policy.schedule(idleSeconds: 60).interval == .seconds(2))
        #expect(policy.schedule(idleSeconds: 59.9).interval == .milliseconds(500))
    }

    @Test("Unknown idle time falls back to the active schedule")
    func unknownIdle() {
        #expect(policy.schedule(idleSeconds: .nan).interval == .milliseconds(500))
        #expect(policy.schedule(idleSeconds: -1).interval == .milliseconds(500))
    }
}
