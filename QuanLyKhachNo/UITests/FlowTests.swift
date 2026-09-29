import XCTest
final class FlowTests: XCTestCase {
    func testCreateVisitBackAndRelaunch() {
        let app = XCUIApplication(); app.launchArguments = ["--uitest", "--reset"]; app.launch()
        let add = app.buttons["add-customer"]
        XCTAssertTrue(add.waitForExistence(timeout: 15)); add.tap()
        let code = app.textFields["customer-code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5)); code.tap(); code.typeText("KH-TEST-001")
        let name = app.textFields["customer-name"]; name.tap(); name.typeText("Khach kiem thu")
        app.buttons["save-customer"].tap()
        let row = app.buttons["customer-KH-TEST-001"]
        XCTAssertTrue(row.waitForExistence(timeout: 8)); row.tap()
        app.buttons["add-visit"].tap()
        let note = app.textViews["visit-note"]
        XCTAssertTrue(note.waitForExistence(timeout: 5)); note.tap(); note.typeText("Da gap khach, hen lien he lai.")
        app.buttons["save-visit"].tap()
        XCTAssertTrue(app.staticTexts["Da gap khach, hen lien he lai."].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        app.terminate(); app.launchArguments = ["--uitest"]; app.launch()
        XCTAssertTrue(app.buttons["customer-KH-TEST-001"].waitForExistence(timeout: 10))
        app.buttons["customer-KH-TEST-001"].tap()
        XCTAssertTrue(app.staticTexts["Da gap khach, hen lien he lai."].waitForExistence(timeout: 5))
    }
}
