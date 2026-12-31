import XCTest

final class ViceNavLaunchTests: XCTestCase {
    func testMapControlsAndRadio() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Search locations"].waitForExistence(timeout:30))
        let rotate = app.buttons["Rotate map"]
        XCTAssertTrue(rotate.exists)
        rotate.tap()
        app.buttons["Reset map"].tap()
        XCTAssertTrue(app.buttons["Map filters"].exists)
        app.buttons["Map filters"].tap()
        XCTAssertTrue(app.buttons["None"].waitForExistence(timeout:5))
        app.buttons["None"].tap()
        app.buttons["Map filters"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout:5))
        search.tap(); search.typeText("Gas stations")
        XCTAssertTrue(app.buttons["Gas stations"].waitForExistence(timeout:5))
        app.buttons["Gas stations"].tap()
        app.buttons["Done"].tap()
        app.buttons["Toggle tilted map"].tap()
        app.buttons["Reset map"].tap()
        app.buttons["Vice Radio"].tap()
        XCTAssertTrue(app.buttons["Import audio"].waitForExistence(timeout:10))
        XCTAssertTrue(app.staticTexts["Drop audio or video here"].exists)
        app.buttons["Done"].tap()
    }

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
