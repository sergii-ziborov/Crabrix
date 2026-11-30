import XCTest

/// Creates a database in the project terminal, then browses and edits it from
/// the file navigator. Runs only in disposable QA simulators. Set
/// TEST_RUNNER_CRABRIX_SCREENSHOT_DIR to also write the screenshots there.
@MainActor
final class DatabaseBrowserUITests: XCTestCase {
    private let app = XCUIApplication()

    func testTerminalDatabaseOpensInTheBrowserAndBackInTheTerminal() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-crabrix.appearance", "dark", "-CrabrixTab", "build", "--crabrix-auto-terminal"]
        app.launch()

        let command = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "command")).firstMatch
        XCTAssertTrue(command.waitForExistence(timeout: 90))
        command.tap()
        command.typeText("sqlite3 tasks.db \"create table if not exists tasks(id integer primary key, title text not null, "
            + "done boolean default 0, score real); delete from tasks; insert into tasks(title, score) values "
            + "('Buy milk', 1.5), ('Write tests', null), ('Ship 1.2.2', 3)\"\n")
        let changed = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "row(s) changed")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 20))
        capture("1-terminal-create")

        openFiles()
        let database = app.buttons["project-database-tasks.db"]
        XCTAssertTrue(database.waitForExistence(timeout: 10))
        capture("2-navigator")
        database.tap()
        let firstRow = element("database-row-0")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Buy milk"].exists)
        capture("3-data")

        firstRow.tap()
        let title = element("database-field-title")
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        title.typeText(" today")
        capture("4-row-editor")
        app.buttons["database-save-row"].tap()
        XCTAssertTrue(app.staticTexts["Buy milk today"].waitForExistence(timeout: 10))

        app.buttons["database-add-row"].tap()
        let newTitle = element("database-field-title")
        XCTAssertTrue(newTitle.waitForExistence(timeout: 10))
        newTitle.tap()
        newTitle.typeText("Added in the browser")
        app.buttons["database-save-row"].tap()
        XCTAssertTrue(app.staticTexts["Added in the browser"].waitForExistence(timeout: 10))

        app.buttons["Schema"].tap()
        XCTAssertTrue(app.staticTexts["CREATE STATEMENT"].waitForExistence(timeout: 10))
        capture("5-schema")

        app.buttons["SQL"].tap()
        let sql = element("database-sql")
        XCTAssertTrue(sql.waitForExistence(timeout: 10))
        sql.tap()
        sql.typeText("update tasks set done = 1 where score is not null")
        app.buttons["database-run"].tap()
        XCTAssertTrue(app.staticTexts["Done. 2 rows changed."].waitForExistence(timeout: 10))
        capture("6-sql")

        app.buttons["database-actions"].tap()
        app.buttons["Open in the Terminal"].tap()
        XCTAssertTrue(command.waitForExistence(timeout: 10))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", "sqlite3 tasks.db "), object: command
        )], timeout: 10), .completed)
        command.typeText("\"select title, done from tasks order by id\"\n")
        let read = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Added in the browser")).firstMatch
        XCTAssertTrue(read.waitForExistence(timeout: 20), "The terminal reads rows the browser wrote")
        capture("7-terminal-prefill")

        openFiles()
        app.buttons["project-add-menu"].tap()
        app.buttons["New SQLite Database"].tap()
        let name = element("new-database-name")
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("notes\(Int.random(in: 1000...9999))")
        capture("8-new-database")
        app.buttons["new-database-create"].tap()
        XCTAssertTrue(app.staticTexts["No tables yet"].waitForExistence(timeout: 10))
        capture("9-empty-database")
    }

    private func openFiles() {
        let show = app.buttons["Show files"]
        if show.waitForExistence(timeout: 5) { show.tap() }
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func capture(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let directory = ProcessInfo.processInfo.environment["CRABRIX_SCREENSHOT_DIR"] {
            try? screenshot.pngRepresentation.write(to: URL(fileURLWithPath: directory).appending(path: "crabrix-dbview-\(name).png"))
        }
    }
}
