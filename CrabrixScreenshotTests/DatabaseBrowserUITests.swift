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

    /// 1.2.3: design a table, add a row, relate a second table, see the
    /// diagram, and watch Explain turn a scan into an index search.
    func testDesignTableRelationsDiagramAndQueryPlan() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-crabrix.appearance", "dark", "-CrabrixTab", "build", "--crabrix-auto-terminal"]
        app.launch()
        let command = app.textFields.matching(NSPredicate(format: "placeholderValue == %@", "command")).firstMatch
        XCTAssertTrue(command.waitForExistence(timeout: 90))

        openFiles()
        let newDatabase = app.buttons["project-new-database"]
        XCTAssertTrue(newDatabase.waitForExistence(timeout: 15))
        newDatabase.tap()
        let name = element("new-database-name")
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("library\(Int.random(in: 1000...9999))")
        app.buttons["new-database-create"].tap()
        XCTAssertTrue(app.staticTexts["No tables yet"].waitForExistence(timeout: 10), "a new database opens on this device")

        element("database-empty-create-table").tap()
        let tableName = element("table-designer-name")
        XCTAssertTrue(tableName.waitForExistence(timeout: 10))
        tableName.tap()
        tableName.typeText("authors")
        capture("10-table-designer")
        let preview = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "CREATE TABLE \"authors\"")).firstMatch
        for _ in 0..<4 where !preview.exists { app.swipeUp() }
        XCTAssertTrue(preview.waitForExistence(timeout: 5), "the designer previews its SQL")
        capture("10b-table-designer-sql")
        app.buttons["table-designer-save"].tap()
        XCTAssertTrue(element("database-notice").waitForExistence(timeout: 10))

        app.buttons["database-add-row"].tap()
        let authorName = element("database-field-name")
        XCTAssertTrue(authorName.waitForExistence(timeout: 10))
        authorName.tap()
        authorName.typeText("Ursula")
        app.buttons["database-save-row"].tap()
        XCTAssertTrue(app.staticTexts["Ursula"].waitForExistence(timeout: 10))

        app.buttons["SQL"].tap()
        let sql = element("database-sql")
        XCTAssertTrue(sql.waitForExistence(timeout: 10))
        sql.tap()
        sql.typeText("create table books(id integer primary key, title text not null, author_id integer references authors(id))")
        capture("11-sql-highlighted")
        app.buttons["database-run"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Done.")).firstMatch.waitForExistence(timeout: 10))

        app.buttons["Diagram"].tap()
        XCTAssertTrue(element("diagram-table-books").waitForExistence(timeout: 10))
        XCTAssertTrue(element("diagram-table-authors").exists)
        capture("12-diagram")

        app.buttons["SQL"].tap()
        sql.tap()
        sql.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 3) { app.menuItems["Select All"].tap() }
        sql.typeText("select * from books where author_id = 1")
        app.buttons["database-explain"].tap()
        XCTAssertTrue(element("database-plan").waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "SCAN books")).firstMatch.exists)
        capture("13-plan-scan")

        element("database-table-picker").tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "books")).firstMatch.tap()
        app.buttons["Schema"].tap()
        XCTAssertTrue(element("schema-relations").waitForExistence(timeout: 10))
        capture("14-schema-relations")
        app.buttons["schema-create-index"].tap()
        let column = app.buttons.matching(NSPredicate(format: "label == %@", "author_id")).firstMatch
        XCTAssertTrue(column.waitForExistence(timeout: 10))
        column.tap()
        app.buttons.matching(NSPredicate(format: "label == %@", "title")).firstMatch.tap()
        let indexPreview = element("index-sql-preview")
        for _ in 0..<3 where !indexPreview.exists { app.collectionViews.firstMatch.swipeUp() }
        XCTAssertTrue(indexPreview.waitForExistence(timeout: 5))
        XCTAssertTrue(indexPreview.label.contains("(\"author_id\", \"title\")"))
        app.buttons["index-create"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "idx_books_author_id_title")).firstMatch
            .waitForExistence(timeout: 10))

        app.buttons["SQL"].tap()
        app.buttons["database-explain"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "INDEX idx_books_author_id_title")).firstMatch
            .waitForExistence(timeout: 10))
        capture("15-plan-index")

        app.buttons["database-actions"].tap()
        XCTAssertTrue(app.buttons["database-import"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["database-new-table"].exists)
        capture("16-actions-menu")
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
