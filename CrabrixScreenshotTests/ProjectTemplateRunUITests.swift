import XCTest
import UIKit

/// Creates the Tokio, Axum and SQLite templates through the real Create sheet,
/// runs them on the bundled toolchain and drives the terminal chips. The first
/// Tokio/Axum builds download crates, so this runs only in disposable QA
/// simulators: set TEST_RUNNER_CRABRIX_RUN_TEMPLATE_QA=1.
@MainActor
final class ProjectTemplateRunUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        guard ProcessInfo.processInfo.environment["CRABRIX_RUN_TEMPLATE_QA"] == "1" else {
            throw XCTSkip("Set CRABRIX_RUN_TEMPLATE_QA=1 to download crates and run the templates.")
        }
        continueAfterFailure = false
    }

    func testTokioTemplateRunsAndTests() throws {
        create("Tokio Tasks", name: "qa-tokio")
        run(expecting: "nothing lost: true", timeout: 1500, capture: "template-tokio-run")
        unitTests(passing: 3, timeout: 900, capture: "template-tokio-test")
    }

    func testAxumTemplateAnswersInMemoryRequests() throws {
        create("Axum Router (in memory)", name: "qa-axum")
        run(expecting: "-> 404 Not Found", timeout: 2400, capture: "template-axum-run")
        for status in ["-> 201 Created", "-> 409 Conflict", "-> 200 OK"] {
            XCTAssertTrue(text(status).exists, status)
        }
        unitTests(passing: 3, timeout: 1500, capture: "template-axum-test")
    }

    func testSQLiteTemplateReachesItsDatabase() throws {
        create("SQLite App", name: "qa-sqlite")
        run(expecting: "]   1  Hello from SQLite", timeout: 600, capture: "template-sqlite-run")
        terminal(tap: "sqlite3 app.db .read migrations/001_init.sql", expecting: "row(s) changed", timeout: 60,
                 capture: "template-sqlite-migrate")
        terminal(fill: "cargo run -- …", typing: "add Buy oat milk\n", expecting: "added: Buy oat milk",
                 timeout: 600, capture: "template-sqlite-add")
        terminal(fill: "sqlite3 app.db …", typing: "\"SELECT 'notes=' || count(*) FROM notes\"\n",
                 expecting: "notes=2", timeout: 60, capture: "template-sqlite-select")
        unitTests(passing: 5, timeout: 600, capture: "template-sqlite-test")
    }

    // MARK: - Steps

    private func create(_ title: String, name: String) {
        XCUIDevice.shared.orientation = .portrait
        app.terminate()
        app.launchArguments = ["-crabrix.appearance", "dark", "-CrabrixTab", "projects"]
        app.launch()
        let newProject = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "New Project")).firstMatch
        XCTAssertTrue(newProject.waitForExistence(timeout: 60))
        newProject.tap()
        let field = app.textFields["Project name"]
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.tap()
        let prefilled = (field.value as? String)?.count ?? 0
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: prefilled + 2))
        field.typeText("\(name)-\(Int(Date().timeIntervalSince1970) % 100_000)")
        app.buttons["Hide keyboard"].firstMatch.tap()
        let template = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        reveal(template)
        template.tap()
        let create = app.buttons["Create Rust Project"]
        reveal(create)
        capture("\(name)-create-sheet")
        create.tap()
    }

    private func run(expecting output: String, timeout: TimeInterval, capture name: String) {
        let run = app.buttons["Run project"].firstMatch
        XCTAssertTrue(run.waitForExistence(timeout: 60))
        let started = Date()
        run.tap()
        showOutput()
        wait(for: output, timeout: timeout, capture: name)
        print("TEMPLATE TIMING", name, String(format: "%.1f s", Date().timeIntervalSince(started)))
    }

    private func terminal(tap chip: String, expecting output: String, timeout: TimeInterval, capture name: String) {
        openTerminal()
        let started = Date()
        tapChip(chip)
        wait(for: output, timeout: timeout, capture: name)
        print("TEMPLATE TIMING", name, String(format: "%.1f s", Date().timeIntervalSince(started)))
    }

    /// `cargo test` from its chip; the Output tab lists one PASSED row per test.
    private func unitTests(passing count: Int, timeout: TimeInterval, capture name: String) {
        openTerminal()
        let started = Date()
        tapChip("cargo test")
        // Results arrive together, so counting rows cannot see a partial run. A
        // DisclosureGroup row may expose its state as a text or as a button label.
        func rows(_ state: String) -> Int {
            max(app.staticTexts.matching(NSPredicate(format: "label == %@", state)).count,
                app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", state)).count)
        }
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline, rows("PASSED") < count, rows("FAILED") == 0 {
            dismissCelebration()
            _ = app.staticTexts["SELECTED-ENTRY UNIT TESTS"].waitForExistence(timeout: 5)
        }
        capture(name)
        XCTAssertEqual(rows("PASSED"), count, "unit tests did not all pass")
        XCTAssertEqual(rows("FAILED"), 0)
        print("TEMPLATE TIMING", name, String(format: "%.1f s", Date().timeIntervalSince(started)))
    }

    private func terminal(fill chip: String, typing: String, expecting output: String,
                          timeout: TimeInterval, capture name: String) {
        openTerminal()
        let field = app.textFields["Terminal command"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        // Start from an empty buffer so the reply is the visible, rendered line.
        field.tap()
        field.typeText("clear\n")
        tapChip(chip)
        let started = Date()
        field.typeText(typing)
        wait(for: output, timeout: timeout, capture: name)
        print("TEMPLATE TIMING", name, String(format: "%.1f s", Date().timeIntervalSince(started)))
    }

    private func openTerminal() {
        dismissCelebration()
        XCTAssertTrue(tapDockTab("terminal"))
    }

    /// The workspace can mount the dock tabs twice (inline and floating); tap the visible one.
    @discardableResult
    private func tapDockTab(_ name: String) -> Bool {
        let tabs = app.buttons.matching(identifier: "build-dock-\(name)")
        guard tabs.firstMatch.waitForExistence(timeout: 10) else { return false }
        for _ in 0..<10 {
            for index in 0..<tabs.count where onScreen(tabs.element(boundBy: index)) {
                tabs.element(boundBy: index).tap()
                return true
            }
            // An achievement card may still be animating in over the dock.
            dismissCelebration()
        }
        return false
    }

    /// Visible without asking XCUITest for a hit point, which fails hard for
    /// elements scrolled out of a horizontal row.
    private func onScreen(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame, window = app.windows.firstMatch.frame
        return !frame.isEmpty && frame.minX >= 0 && frame.maxX <= window.maxX + 1
            && window.contains(CGPoint(x: frame.midX, y: frame.midY)) && !app.buttons["Nice"].exists
    }

    private func showOutput() {
        tapDockTab("output")
    }

    /// A first successful run can unlock an achievement card over the workspace.
    private func dismissCelebration() {
        let nice = app.buttons["Nice"]
        if nice.waitForExistence(timeout: 2), nice.isHittable { nice.tap() }
    }

    private func wait(for output: String, timeout: TimeInterval, capture name: String) {
        let deadline = Date().addingTimeInterval(timeout)
        let match = text(output)
        while Date() < deadline {
            if match.exists { break }
            // The package sheet opens on the first download; output is behind it.
            let close = app.buttons["Close package downloads"]
            if close.exists, close.isHittable {
                capture(name + "-packages")
                close.tap()
                showOutput()
            }
            let nice = app.buttons["Nice"]
            if nice.exists, nice.isHittable { nice.tap() }
            _ = match.waitForExistence(timeout: 5)
        }
        capture(name)
        XCTAssertTrue(match.exists, "\(output) did not appear within \(Int(timeout)) s")
    }

    private func text(_ fragment: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", fragment)).firstMatch
    }

    private func reveal(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15))
        for _ in 0..<10 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.isHittable)
    }

    /// Taps the chip with this title, scrolling the chip row when it is out of view.
    /// A partly visible chip is tapped inside its visible part.
    private func tapChip(_ title: String) {
        let matches = app.buttons.matching(NSPredicate(format: "label == %@", title))
        for _ in 0..<8 {
            // A late achievement card can swallow the tab tap; reopen the terminal.
            if !matches.firstMatch.waitForExistence(timeout: 3) || app.buttons["Nice"].exists {
                openTerminal(); continue
            }
            let window = app.windows.firstMatch.frame
            for index in 0..<matches.count {
                let frame = matches.element(boundBy: index).frame
                let visible = frame.intersection(window)
                guard !frame.isEmpty, visible.width >= 30, window.contains(CGPoint(x: visible.midX, y: visible.midY)) else { continue }
                app.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: visible.midX, dy: visible.midY)).tap()
                return
            }
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'cargo ' OR label BEGINSWITH 'sqlite3 ' OR label IN {'help', 'ls', 'tree', 'history', 'clear'}"))
            if let chip = (0..<row.count).map(row.element(boundBy:)).first(where: onScreen) {
                if matches.firstMatch.frame.midX < window.midX { chip.swipeRight(velocity: .slow) }
                else { chip.swipeLeft(velocity: .slow) }
            }
        }
        XCTFail("No visible chip \(title)")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
