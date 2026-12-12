import Application
import Foundation
import Infrastructure
import Testing

@Suite("Preferences storage")
struct PreferencesStoreTests {
    @Test("Preferences survive a relaunch; nothing stored yet gives the defaults")
    func roundTrip() throws {
        let name = "hypomnix.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = UserDefaultsPreferences(defaults: defaults)
        #expect(store.load() == Preferences())

        var preferences = Preferences()
        preferences.capacity = 40
        preferences.captureImages = false
        preferences.appearance = .dark
        preferences.notifications = true
        store.save(preferences)

        #expect(UserDefaultsPreferences(defaults: defaults).load() == preferences)
    }
}
