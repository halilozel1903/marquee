import XCTest

/// Uses the live store and the buttons of the remote.
final class MarqueeTests: AppTestCase {
    private let remote = XCUIRemote.shared

    private func press(_ button: XCUIRemote.Button, times: Int = 1) {
        for _ in 0..<times {
            remote.press(button)
            sleep(1)
        }
    }

    func testChartsAndATitle() throws {
        waitFor(app.staticTexts["Top Movies"], timeout: 30)
        waitFor(app.staticTexts["Top Series"])
        sleep(15) // the charts and the posters load on their own
        XCTAssertFalse(app.buttons["Try Again"].exists, "a chart did not load")
        press(.down)
        press(.right, times: 2)
        sleep(2)
        try screenshot("home")

        press(.select)
        waitFor(app.buttons["View in the Store"], timeout: 30)
        sleep(4)
        try screenshot("title")

        let trailer = app.buttons["Play Trailer"]
        if trailer.exists {
            press(.select)
            sleep(6)
            XCTAssertFalse(trailer.isHittable, "the trailer is not on the screen")
            press(.menu)
        }
        press(.menu)
        waitFor(app.staticTexts["Top Movies"])
    }

    func testSearch() throws {
        waitFor(app.staticTexts["Top Movies"], timeout: 30)
        sleep(10)
        press(.menu) // to the tab bar
        press(.up, times: 3)
        press(.right, times: 3)
        sleep(2)
        let field = app.searchFields.firstMatch
        waitFor(field)
        press(.down)
        field.typeText("harry potter")
        sleep(12)
        XCTAssertGreaterThan(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'potter'")).count, 1)
        try screenshot("search")
    }
}
