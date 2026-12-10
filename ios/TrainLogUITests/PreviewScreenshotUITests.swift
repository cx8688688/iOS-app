import XCTest

final class PreviewScreenshotUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureMainTabScreenshots() {
        let app = XCUIApplication()
        app.launch()

        sleep(2)
        capture(name: "01-home")

        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 5))

        if tabBar.buttons["计划"].exists {
            tabBar.buttons["计划"].tap()
            sleep(1)
            capture(name: "02-plan")
        }

        if tabBar.buttons["记录"].exists {
            tabBar.buttons["记录"].tap()
            sleep(1)
            capture(name: "03-records")
        }

        if tabBar.buttons["自己"].exists {
            tabBar.buttons["自己"].tap()
            sleep(1)
            capture(name: "04-profile")
        }
    }

    private func capture(name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
