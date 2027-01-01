import XCTest

final class ViceNavLaunchTests: XCTestCase {
    func testMapControlsAndRadio() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Search locations"].waitForExistence(timeout:30))
        func tap(_ id:String) throws {
            let button=app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout:12),id)
            let ready=expectation(for:NSPredicate(format:"hittable == true"),evaluatedWith:button)
            wait(for:[ready],timeout:10)
            button.tap()
        }
        try tap("Rotate map")
        try tap("Reset map")
        try tap("filterOpen")
        try tap("filter-None")
        try tap("filterOpen")
        let search=app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout:8))
        search.tap();search.typeText("Gas stations")
        try tap("filter-Gas stations")
        try tap("filterDone")
        try tap("Toggle tilted map")
        XCTAssertEqual(app.buttons["Toggle tilted map"].value as? String,"3D")
        try tap("Reset map")
        try tap("radioOpen")
        XCTAssertTrue(app.buttons["radioImport"].waitForExistence(timeout:10))
        XCTAssertTrue(app.staticTexts["Drop audio or video here"].waitForExistence(timeout:10))
        try tap("radioDone")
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
