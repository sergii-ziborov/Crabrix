import XCTest

/// Owner feedback on 1.2.2 (1 Dec 2026), checked in the running app:
/// a downloaded course stays in view when it moves up to My courses, the course
/// path opens with an overview, and a sideways swipe on code scrolls the code
/// instead of turning the lesson page.
@MainActor
final class LearnFeedbackUITests: XCTestCase {
    private let app = XCUIApplication()

    func test1DownloadedCourseStaysInView() throws {
        // Runs first: the two tests after it open the Axum course it installs.
        launch(["-CrabrixTab", "learn"])
        let installed = app.otherElements["learn-course-axum"]
        try XCTSkipIf(installed.exists, "Axum is already installed on this simulator; erase it to rerun")

        let download = app.buttons["Download Axum for offline use"]
        scrollTo(download)
        XCTAssertTrue(download.isHittable, "Axum must be offered")
        download.tap()
        let confirm = app.buttons.matching(NSPredicate(
            format: "label MATCHES %@", "^Download [0-9][0-9,. ]* (bytes|KB|MB|GB|TB)$"
        )).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        confirm.tap()

        XCTAssertTrue(installed.waitForExistence(timeout: 180), "Axum must install")
        // No scrolling by the test: the list itself has to follow the course.
        let visible = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: installed)
        wait(for: [visible], timeout: 5)
        capture("feedback-01-installed-in-view")
    }

    func test2CoursePathShowsOverview() throws {
        launch(["-CrabrixTab", "learn", "-CrabrixLearn", "axum"])
        let toggle = app.buttons["course-overview-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 20), "Axum path shows the overview card")
        capture("feedback-02-path-overview")
        toggle.tap()
        XCTAssertTrue(app.staticTexts["WHY AXUM"].waitForExistence(timeout: 5))
        capture("feedback-03-overview-expanded")
        app.swipeUp()
        capture("feedback-04-overview-comparison")
        app.swipeUp()
        app.swipeUp()
        capture("feedback-05-path-titles")
    }

    func test3SwipeOnCodeDoesNotTurnThePage() throws {
        launch(["-CrabrixTab", "learn", "-CrabrixLearn", "axum-router-oneshot"])
        XCTAssertTrue(app.otherElements["lesson-page-heading"].waitForExistence(timeout: 20))
        let step1 = app.staticTexts["LESSON · STEP 1 OF 3"]
        XCTAssertTrue(step1.exists)

        // The page itself still pages.
        app.otherElements["lesson-page-heading"].swipeLeft()
        let step2 = app.staticTexts["LESSON · STEP 2 OF 3"]
        XCTAssertTrue(step2.waitForExistence(timeout: 5), "a swipe on text turns the page")

        let code = app.descendants(matching: .any)["Code example"].firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        scrollTo(code)
        code.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(step2.exists, "a swipe on code scrolls the code and stays on step 2")
        XCTAssertFalse(app.staticTexts["LESSON · STEP 3 OF 3"].exists)
        capture("feedback-06-code-scrolled")
    }

    private func scrollTo(_ element: XCUIElement) {
        for _ in 0..<14 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
    }

    private func launch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = ["-crabrix.appearance", "light"] + arguments
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
        Thread.sleep(forTimeInterval: 6)
    }

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(name + ".png")
        try? screenshot.pngRepresentation.write(to: path)
        print("FEEDBACK_IMAGE_PATH \(path.path)")
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
