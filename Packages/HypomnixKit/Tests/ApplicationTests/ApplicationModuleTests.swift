import Testing
@testable import Application

@Test func applicationModuleLinks() {
    #expect(String(describing: ApplicationModule.self) == "ApplicationModule")
}
