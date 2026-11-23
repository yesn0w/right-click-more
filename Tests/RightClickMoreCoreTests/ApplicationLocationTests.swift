import XCTest
@testable import RightClickMoreCore

final class ApplicationLocationTests: XCTestCase {
    func testFindsOwnerInSystemUserAndCustomLocations() throws {
        for path in [
            "/Applications/Right Click More.app",
            "/Users/example/Applications/Right Click More.app",
            "/Users/example/工具/My Renamed App.app"
        ] {
            let app = URL(fileURLWithPath: path, isDirectory: true)
            let extensionURL = app.appendingPathComponent("Contents/PlugIns/RightClickMoreFinder.appex", isDirectory: true)
            XCTAssertEqual(try ApplicationLocation.containingApplication(forExtensionAt: extensionURL), app)
        }
    }

    func testMultipleCopiesResolveToTheirOwnContainer() throws {
        let system = URL(fileURLWithPath: "/Applications/Right Click More.app/Contents/PlugIns/RightClickMoreFinder.appex")
        let personal = URL(fileURLWithPath: "/Users/example/Applications/Right Click More.app/Contents/PlugIns/RightClickMoreFinder.appex")
        XCTAssertEqual(try ApplicationLocation.containingApplication(forExtensionAt: system).path,
                       "/Applications/Right Click More.app")
        XCTAssertEqual(try ApplicationLocation.containingApplication(forExtensionAt: personal).path,
                       "/Users/example/Applications/Right Click More.app")
    }

    func testRejectsUnembeddedExtensionsAndInvalidLayouts() {
        let paths = [
            "/Applications/RightClickMoreFinder.appex",
            "/Applications/Right Click More.app/Contents/Resources/RightClickMoreFinder.appex",
            "/Applications/Right Click More.app/Other/PlugIns/RightClickMoreFinder.appex",
            "/Applications/NotAnApp/Contents/PlugIns/RightClickMoreFinder.appex",
            "/Applications/Right Click More.app"
        ]
        let urls = paths.map { URL(fileURLWithPath: $0) } + [
            URL(string: "https://example.com/App.app/Contents/PlugIns/Extension.appex")!
        ]
        for url in urls {
            XCTAssertThrowsError(try ApplicationLocation.containingApplication(forExtensionAt: url)) {
                XCTAssertEqual(($0 as? AppFailure)?.code, .launchFailed)
            }
        }
    }
}
