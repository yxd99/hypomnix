import Domain
import Testing
@testable import Application

@Suite("Preferences")
struct PreferencesTests {
    @Test("Defaults follow the brief: capacity 25, text and images on, files off, system appearance")
    func defaults() {
        let preferences = Preferences()
        #expect(preferences.capacity == 25)
        #expect(preferences.captureText && preferences.captureImages && !preferences.captureFiles)
        #expect(preferences.appearance == .system)
        #expect(!preferences.notifications)
    }

    @Test("Capture toggles map to the capture policy, keeping its size limits")
    func policy() {
        var preferences = Preferences()
        preferences.captureText = false
        preferences.captureFiles = true
        let policy = preferences.capturePolicy
        #expect(!policy.captureText && policy.captureImages && policy.captureFiles)
        #expect(policy.maxImageBytes == CapturePolicy().maxImageBytes)
    }

    @Test("Capacity is clamped to the allowed range")
    func clamp() {
        var preferences = Preferences()
        preferences.capacity = 0
        #expect(preferences.historyCapacity.value == Preferences.capacityRange.lowerBound)
        preferences.capacity = 10000
        #expect(preferences.historyCapacity.value == Preferences.capacityRange.upperBound)
    }
}
