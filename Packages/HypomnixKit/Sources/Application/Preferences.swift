public import Domain

/// User preferences from the Settings window. Never holds clipboard content.
public struct Preferences: Codable, Equatable, Sendable {
    public enum Appearance: String, Codable, CaseIterable, Sendable {
        case system, light, dark
    }

    /// Assumption: 5 to 200 places; the brief only fixes the default of 25.
    public static let capacityRange = 5 ... 200

    public var capacity: Int
    public var captureText: Bool
    public var captureImages: Bool
    public var captureFiles: Bool
    public var appearance: Appearance
    /// Notify only when the table is full or a kept file goes missing.
    public var notifications: Bool

    public init(
        capacity: Int = HistoryCapacity.default.value,
        captureText: Bool = true,
        captureImages: Bool = true,
        captureFiles: Bool = false,
        appearance: Appearance = .system,
        notifications: Bool = false
    ) {
        self.capacity = capacity
        self.captureText = captureText
        self.captureImages = captureImages
        self.captureFiles = captureFiles
        self.appearance = appearance
        self.notifications = notifications
    }

    public var historyCapacity: HistoryCapacity {
        let clamped = min(max(capacity, Self.capacityRange.lowerBound), Self.capacityRange.upperBound)
        return HistoryCapacity(clamped) ?? .default
    }

    public var capturePolicy: CapturePolicy {
        var policy = CapturePolicy()
        policy.captureText = captureText
        policy.captureImages = captureImages
        policy.captureFiles = captureFiles
        return policy
    }
}

/// Where preferences are kept between launches.
public protocol PreferencesStore: Sendable {
    func load() -> Preferences
    func save(_ preferences: Preferences)
}
