import XCTest

final class ViceNavLaunchTests: XCTestCase {
    func testOfflineMapLaunchAndSearch() throws {
        let app = XCUIApplication()
        app.launch()
        let search = app.buttons["Search locations"]
        XCTAssertTrue(search.waitForExistence(timeout: 30), "Bundled map should load and show its search button")
        XCTAssertTrue(app.buttons["Your progress"].exists)
        search.tap()
        XCTAssertTrue(app.navigationBars["Explore"].waitForExistence(timeout: 10))
    }
}
