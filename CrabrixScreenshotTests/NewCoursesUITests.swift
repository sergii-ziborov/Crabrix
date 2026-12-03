import XCTest

/// Tokio, SQLite and Axum end to end: download each production-signed pack
/// through the bundled catalog 28 flow, then open its course path and a lab.
@MainActor
final class NewCoursesUITests: XCTestCase {
    private let app = XCUIApplication()

    func testDownloadAndOpenTokioSQLiteAndAxum() throws {
        continueAfterFailure = true
        let courses: [(id: String, offer: String, lessons: Int, lab: String)] = [
            ("tokio", "Tokio in Practice", 22, "tokio-producer-consumer-lab"),
            ("sqlite", "SQLite for Your App", 21, "sqlite-migrate-v2"),
            ("axum", "Axum", 21, "axum-task-service"),
        ]
        for course in courses {
            launch(["-CrabrixTab", "learn"])
            let installed = app.otherElements["learn-course-\(course.id)"]
            if !installed.exists {
                let download = app.buttons["Download \(course.offer) for offline use"]
                scrollTo(download)
                XCTAssertTrue(download.waitForExistence(timeout: 20), "\(course.id) must be offered by catalog 28")
                download.tap()
                let confirm = app.buttons.matching(NSPredicate(
                    format: "label MATCHES %@", "^Download [0-9][0-9,. ]* (bytes|KB|MB|GB|TB)$"
                )).firstMatch
                XCTAssertTrue(confirm.waitForExistence(timeout: 10))
                confirm.tap()
            }
            scrollTo(installed)
            XCTAssertTrue(installed.waitForExistence(timeout: 180), "\(course.id) pack must download and install")
            capture("new-course-\(course.id)-01-learn")

            launch(["-CrabrixTab", "learn", "-CrabrixLearn", course.id])
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(
                format: "label ENDSWITH %@", "of \(course.lessons) lessons"
            )).firstMatch.waitForExistence(timeout: 20), "\(course.id) path shows \(course.lessons) lessons")
            capture("new-course-\(course.id)-02-path")

            launch(["-CrabrixTab", "learn", "-CrabrixLearn", course.lab])
            XCTAssertTrue(app.otherElements["lesson-page-heading"].waitForExistence(timeout: 20), course.lab)
            capture("new-course-\(course.id)-03-lab")
            app.swipeUp()
            capture("new-course-\(course.id)-04-lab-scrolled")
        }
    }

    private func scrollTo(_ element: XCUIElement) {
        for _ in 0..<14 {
            if element.exists && element.isHittable { return }
            app.swipeUp()
        }
    }

    private func launch(_ arguments: [String]) {
        app.terminate()
        app.launchArguments = ["-crabrix.appearance", "dark"] + arguments
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
        Thread.sleep(forTimeInterval: 8)
    }

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(name + ".png")
        try? screenshot.pngRepresentation.write(to: path)
        print("NEW_COURSE_IMAGE_PATH \(path.path)")
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
