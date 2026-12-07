import XCTest
import UIKit

@MainActor
final class RustDebuggerUITests: XCTestCase {
    func testAtlasOfflineStepsAndPersonalCopyKeepLearningAndEditorIntact() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-CrabrixTab", "learn", "-CrabrixLearn", "algorithm.linear-scan.model",
            "--crabrix-atlas-public-course-fixture", "-crabrix.appearance",
            UIDevice.current.userInterfaceIdiom == .pad ? "cyberpunkNeon" : "dark"]
        app.launch()
        let watch = app.buttons["atlas-open-replay"]
        let reading = app.scrollViews["lesson-reading-0"]
        XCTAssertTrue(reading.waitForExistence(timeout: 180), app.debugDescription)
        for _ in 0..<16 where !watch.isHittable { reading.swipeUp() }
        XCTAssertTrue(watch.isHittable, app.debugDescription); watch.tap()
        let play = app.buttons["atlas-replay-play"]
        let download = app.buttons["atlas-download-section"]
        if download.waitForExistence(timeout: 8) { download.tap() }
        XCTAssertTrue(play.waitForExistence(timeout: 90), app.debugDescription)
        let step = app.staticTexts["atlas-replay-step"]
        XCTAssertTrue(step.label.hasPrefix("Step 1 /"))
        for _ in 0..<4 { app.buttons["Next replay step"].tap() }
        XCTAssertTrue(step.label.hasPrefix("Step 5 /"))
        app.buttons["Previous replay step"].tap()
        XCTAssertTrue(step.label.hasPrefix("Step 4 /"))
        capture("native-atlas-data-and-code")
        app.buttons["Restart replay"].tap()
        XCTAssertTrue(step.label.hasPrefix("Step 1 /"))
        app.buttons["Close algorithm replay"].tap()
        // The prepared section is opened again through the actual lesson flow.
        // The loader has no implicit network call during this second open.
        XCTAssertTrue(watch.waitForExistence(timeout: 10)); watch.tap()
        XCTAssertTrue(play.waitForExistence(timeout: 15))
        let open = app.buttons["atlas-open-personal-copy"], scroll = app.scrollViews["atlas-replay-scroll"]
        for _ in 0..<14 where !open.isHittable { scroll.swipeUp() }
        XCTAssertTrue(open.isHittable, app.debugDescription)
        capture("native-atlas-personal-copy")
        open.tap()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue((editor.value as? String ?? "").contains("fn main()"))
        for tab in ["build-dock-code", "build-dock-problems", "build-dock-output", "build-dock-terminal"] {
            XCTAssertTrue(app.buttons[tab].exists)
        }
        app.buttons["Run project"].tap()
        app.buttons["build-dock-output"].tap()
        XCTAssertTrue(app.staticTexts["STDOUT"].waitForExistence(timeout: 120), app.debugDescription)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@ OR label == %@", "2", "2\n")).firstMatch.exists)
        app.buttons["build-dock-code"].tap()
        openProjectSettings(app)
        let debug = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Debug Rust project")).firstMatch
        for _ in 0..<5 where !debug.isHittable { app.scrollViews["project-settings-scroll"].swipeUp() }
        XCTAssertTrue(debug.isHittable, app.debugDescription); debug.tap()
        XCTAssertTrue(app.staticTexts["debugger-location"].waitForExistence(timeout: 120), app.debugDescription)
        capture("native-atlas-personal-debug")
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["Run project"].waitForExistence(timeout: 60))
        app.buttons["build-dock-output"].tap()
        XCTAssertTrue(app.staticTexts["STDOUT"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@ OR label == %@", "2", "2\n")).firstMatch.exists)
        app.buttons["build-dock-code"].tap()
        openProjectSettings(app)
        let back = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Return to lesson")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10), app.debugDescription); back.tap()
        XCTAssertTrue(reading.waitForExistence(timeout: 10))
    }

    func testNativeHTTPSCloneRemoteAndFullRepositoryExport() throws {
        let app = XCUIApplication(); app.launchArguments = ["--crabrix-auto-rust-tools-fixture"]; app.launch()
        XCTAssertTrue(app.textViews["Source code editor"].waitForExistence(timeout: 60))
        openProjectSettings(app)
        let git = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Local Git changes")).firstMatch
        if !git.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(git.waitForExistence(timeout: 10)); git.tap()
        let address = app.textFields["GitHub repository URL"]
        if !address.isHittable { app.scrollViews["local-git-scroll"].swipeUp() }
        XCTAssertTrue(address.waitForExistence(timeout: 15)); address.tap()
        address.typeText("https://github.com/octocat/Hello-World.git")
        let hide = app.buttons["Hide Git keyboard"]
        XCTAssertTrue(hide.waitForExistence(timeout: 10)); hide.tap()
        let clone = app.buttons["Clone as a new project"]
        if !clone.isHittable { app.scrollViews["local-git-scroll"].swipeUp() }
        XCTAssertTrue(clone.isHittable); clone.tap()
        let done = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Cloned Hello-World")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 90), app.debugDescription)
        let scroll = app.scrollViews["local-git-scroll"]
        let remote = app.segmentedControls.buttons["Remote"]
        for _ in 0..<3 where !remote.isHittable { scroll.swipeDown() }
        XCTAssertTrue(remote.isHittable); remote.tap()
        XCTAssertTrue(app.staticTexts["https://github.com/octocat/Hello-World.git"].waitForExistence(timeout: 10))
        app.buttons["Fetch"].tap()
        let fetched = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Fetched origin")).firstMatch
        XCTAssertTrue(fetched.waitForExistence(timeout: 60), app.debugDescription)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "0 ahead · 0 behind")).firstMatch.exists)
        capture("native-git-https-remote")
        app.segmentedControls.buttons["Changes"].tap()
        app.buttons["Save the complete repository"].tap()
        let prepare = app.buttons["Prepare repository export"]
        if !prepare.isHittable { scroll.swipeUp() }
        XCTAssertTrue(prepare.isHittable); prepare.tap()
        let export = app.buttons["Save or share repository"]
        XCTAssertTrue(export.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(export.isEnabled)
        capture("native-git-full-export")
        app.buttons["Close local Git"].tap()
        app.buttons["build-dock-code"].tap()
        XCTAssertTrue((app.textViews["Source code editor"].value as? String ?? "").contains("Hello World"))
        for tab in ["build-dock-code", "build-dock-problems", "build-dock-output", "build-dock-terminal"] {
            XCTAssertTrue(app.buttons[tab].exists)
        }
    }

    func testLocalGitTerminalCommitHistoryAndEditorStayIntact() throws {
        let app = XCUIApplication(); app.launchArguments = ["--crabrix-auto-rust-tools-fixture"]; app.launch()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 60))
        let original = editor.value as? String
        app.buttons["build-dock-terminal"].tap()
        let input = app.textFields["Terminal command"]
        XCTAssertTrue(input.waitForExistence(timeout: 10)); input.tap()
        input.typeText("git config user.name \"UI Tester\"\n")
        input.typeText("git config user.email ui@example.invalid\n")
        input.typeText("git init\n")
        let initialized = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Initialized a new local Git repository")).firstMatch
        XCTAssertTrue(initialized.waitForExistence(timeout: 60), app.debugDescription)
        if app.buttons["terminal-keyboard-toggle"].label == "Hide keyboard" { app.buttons["terminal-keyboard-toggle"].tap() }
        openProjectSettings(app)
        let git = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Local Git changes")).firstMatch
        if !git.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(git.waitForExistence(timeout: 10)); git.tap()
        let selectAll = app.buttons["Select all changes"]
        XCTAssertTrue(selectAll.waitForExistence(timeout: 15)); selectAll.tap()
        let message = app.textFields["git-commit-message"]
        if !message.isHittable { app.scrollViews["local-git-scroll"].swipeUp() }
        XCTAssertTrue(message.waitForExistence(timeout: 10)); message.tap(); message.typeText("Native UI commit")
        let hideKeyboard = app.buttons["Hide Git keyboard"]
        XCTAssertTrue(hideKeyboard.waitForExistence(timeout: 10)); hideKeyboard.tap()
        let commit = app.buttons["Commit 1 selected file(s)"]
        for _ in 0..<3 where !commit.isHittable { app.scrollViews["local-git-scroll"].swipeUp() }
        XCTAssertTrue(commit.isHittable, app.debugDescription); commit.tap()
        let committed = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Committed ")).firstMatch
        XCTAssertTrue(committed.waitForExistence(timeout: 30), app.debugDescription)
        capture("native-git-commit")
        app.scrollViews["local-git-scroll"].swipeDown()
        let history = app.segmentedControls.buttons["History"]
        if !history.isHittable { app.scrollViews["local-git-scroll"].swipeDown() }
        XCTAssertTrue(history.waitForExistence(timeout: 10)); history.tap()
        let version = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Native UI commit")).firstMatch
        XCTAssertTrue(version.waitForExistence(timeout: 10)); version.tap()
        let file = app.scrollViews["local-git-scroll"].buttons.matching(NSPredicate(format: "label == %@", "main.rs")).firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 10), app.debugDescription); file.tap()
        XCTAssertTrue(app.staticTexts["Version to restore"].waitForExistence(timeout: 10))
        capture("native-git-history-preview")
        app.buttons["Close local Git"].tap()
        app.buttons["build-dock-code"].tap()
        XCTAssertEqual(editor.value as? String, original)
        XCTAssertTrue(app.buttons["build-dock-terminal"].exists)
        XCTAssertTrue(app.buttons["build-dock-output"].exists)
    }
    func testRustToolsMenuTerminalAndUndoKeepDockAndSource() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--crabrix-auto-rust-tools-fixture", "-crabrix.appearance", "cyberpunk"]
        app.launch()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 60))
        let original = editor.value as? String
        openProjectSettings(app)
        let format = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Format current Rust file")).firstMatch
        if !format.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(format.waitForExistence(timeout: 10)); format.tap()
        XCTAssertTrue(app.buttons["Run project"].waitForExistence(timeout: 60))
        XCTAssertNotEqual(editor.value as? String, original)
        XCTAssertTrue((editor.value as? String ?? "").contains("Keep this comment 🦀"))
        capture("native-rustfmt-source")
        openProjectSettings(app)
        let undo = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Undo formatting")).firstMatch
        for _ in 0..<3 where !undo.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(undo.waitForExistence(timeout: 10)); undo.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, original)
        app.buttons["build-dock-terminal"].tap()
        let input = app.textFields["Terminal command"]
        XCTAssertTrue(input.waitForExistence(timeout: 10)); input.tap(); input.typeText("cargo test\n")
        let summary = app.staticTexts["SELECTED-ENTRY UNIT TESTS"]
        XCTAssertTrue(summary.waitForExistence(timeout: 120), app.debugDescription)
        XCTAssertTrue(app.staticTexts["PASSED"].exists)
        XCTAssertTrue(app.staticTexts["FAILED"].exists)
        capture("native-unit-test-results")
        app.buttons["build-dock-code"].tap()
        XCTAssertEqual(editor.value as? String, original)
        for tab in ["build-dock-code", "build-dock-problems", "build-dock-output", "build-dock-terminal"] {
            XCTAssertTrue(app.buttons[tab].exists)
        }
    }
    func testSaveFailureAndRecoveryActionsKeepTheEditorIntact() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--crabrix-auto-save-failure-fixture"]
        app.launch()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 60))
        let original = editor.value as? String
        let status = app.buttons["Save failed"]
        XCTAssertTrue(status.waitForExistence(timeout: 15))
        status.tap()
        XCTAssertTrue(app.alerts["Save failed"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.alerts.buttons["Save project to Files…"].exists)
        XCTAssertTrue(app.alerts.buttons["Export current file…"].exists)
        capture("save-failure-recovery-actions")
        app.alerts.buttons["Retry save"].tap()
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, original)
        status.tap()
        app.alerts.buttons["Export current file…"].tap()
        // The rescue uses the same native sharing surface as the project ZIP;
        // Save to Files is available there without a second file-export modal.
        let close = app.buttons["Close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 15), app.debugDescription)
        capture("save-failure-file-export")
        close.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, original)
    }
    func testIncludedWebResourcesBreakpointAndOfflinePreview() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--crabrix-auto-debug-web-fixture"]
        app.launch()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 60))
        XCTAssertTrue((editor.value as? String ?? "").contains("include_str!"))
        if UIDevice.current.userInterfaceIdiom == .phone {
            let edge = editor.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 4, dy: 145))
            let destination = editor.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 220, dy: 145))
            edge.press(forDuration: 0.1, thenDragTo: destination)
            XCTAssertTrue(app.buttons["Close project files"].waitForExistence(timeout: 8), "The edge swipe must still open Files")
            app.buttons["Close project files"].tap()
        }
        let addBreakpoint = app.buttons["Add breakpoint at line 7"]
        let removeBreakpoint = app.buttons["Remove breakpoint at line 7"]
        addBreakpoint.tap()
        XCTAssertTrue(removeBreakpoint.waitForExistence(timeout: 5), app.debugDescription)
        capture("debug-web-resources-breakpoint-set")
        openProjectSettings(app)
        let debug = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Debug Rust project")).firstMatch
        XCTAssertTrue(debug.waitForExistence(timeout: 15)); debug.tap()
        try waitLine(5, in: app, timeout: 120)
        XCTAssertTrue(removeBreakpoint.exists, "The breakpoint must survive Debug preparation")
        app.buttons["Continue"].tap(); try waitLine(7, in: app)
        capture("debug-web-resources-breakpoint")
        app.buttons["Step over"].tap(); try waitLine(8, in: app)
        app.buttons["Remove breakpoint at line 7"].tap()
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["Run project"].waitForExistence(timeout: 60))
        app.buttons["build-dock-output"].tap()
        XCTAssertTrue(app.staticTexts["OFFLINE WEB PREVIEW"].waitForExistence(timeout: 15))
        let counter = app.webViews.buttons["Clicks: 0"].firstMatch
        XCTAssertTrue(counter.waitForExistence(timeout: 20), app.debugDescription)
        counter.tap()
        XCTAssertTrue(app.webViews.buttons["Clicks: 1"].firstMatch.waitForExistence(timeout: 10), "Generated JavaScript must execute after Debug")
        capture("debug-web-resources-preview")
    }
    func testNormalEditorStillAcceptsTouchAndTyping() {
        let app = XCUIApplication(); app.launchArguments = ["--crabrix-auto-debug-fixture"]; app.launch()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 60))
        editor.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 120, dy: 25)).tap()
        if !app.keyboards.firstMatch.waitForExistence(timeout: 3) {
            // A fresh fixture can finish replacing its document after the first
            // AX tree. Re-tap the real editor once its final layout is present.
            editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        }
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 8), app.debugDescription)
        editor.typeText("focus_proof")
        XCTAssertTrue((editor.value as? String ?? "").contains("focus_proof"))
    }
    func testRunStopsAtBreakpointInBorrowingExample() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--crabrix-auto-debug-borrow-fixture", "-crabrix.appearance", "dark"]
        app.launch()
        let add = app.buttons["Add breakpoint at line 4"]
        XCTAssertTrue(add.waitForExistence(timeout: 60))
        add.tap()

        app.buttons["build-dock-problems"].tap()
        app.buttons["Run project"].tap()
        try waitLine(4, in: app, timeout: 120)
        XCTAssertTrue(app.staticTexts["debugger-location"].label.hasPrefix("Breakpoint"))
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["STDOUT"].waitForExistence(timeout: 45))
        let printed = app.staticTexts.matching(NSPredicate(format: "label == %@ OR label == %@", "crab", "crab\n"))
        XCTAssertTrue(printed.firstMatch.waitForExistence(timeout: 10))
    }

    func testDebuggerControlsSourceAndSharingOnNativeDevice() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--crabrix-auto-debug-fixture", "-crabrix.appearance", UIDevice.current.userInterfaceIdiom == .pad ? "cyberpunk" : "dark"]
        app.launch()
        let editor = app.textViews["Source code editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 60))
        openProjectSettings(app)
        let debug = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Debug Rust project")).firstMatch
        XCTAssertTrue(debug.waitForExistence(timeout: 15)); debug.tap()
        try waitLine(6, in: app, timeout: 120)
        app.buttons["Add breakpoint at line 8"].tap()
        capture("native-breakpoint-set")
        XCTAssertTrue(app.buttons["Remove breakpoint at line 8"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["Step over"].tap(); try waitLine(7, in: app)
        app.buttons["Continue"].tap(); try waitLine(8, in: app)
        app.buttons["Step into"].tap(); try waitLine(2, in: app)
        app.buttons["Step over"].tap(); try waitLine(3, in: app)
        capture("native-debug-code")
        app.buttons["Inspect debugger state"].tap()
        XCTAssertTrue(app.staticTexts["Call stack"].waitForExistence(timeout: 10))
        let local = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'c' AND label CONTAINS 'i32' AND label CONTAINS '1'")).firstMatch
        XCTAssertTrue(local.waitForExistence(timeout: 10), "The actual primitive local c must be 1")
        capture("native-debug-locals")
        app.buttons["Close debugger state"].tap()
        app.buttons["Step out"].tap(); try waitLine(9, in: app)
        app.buttons["Remove breakpoint at line 8"].tap()
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["Run project"].waitForExistence(timeout: 60))
        app.buttons["build-dock-output"].tap()
        XCTAssertTrue(app.staticTexts["STDOUT"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@ OR label == %@", "total=6", "total=6\n")).firstMatch.waitForExistence(timeout: 10))
        capture("native-debug-finished")
        app.buttons["build-dock-code"].tap()
        XCTAssertFalse((editor.value as? String ?? "").contains("__crabrix_debug"), "Generated Debug code must never replace the editable source")
        openProjectSettings(app)
        let share = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Share a Playground")).firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 10)); share.tap()
        let hour = app.segmentedControls.buttons["1 hour"]
        XCTAssertTrue(hour.waitForExistence(timeout: 15)); XCTAssertTrue(hour.isSelected)
        capture("native-share-one-hour")
        app.buttons["Close Playground sharing"].tap()
    }
    func testAggregateLocalsFitNativeInspector() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--crabrix-auto-debug-values-fixture", "-crabrix.appearance", "light"]
        app.launch()
        XCTAssertTrue(app.textViews["Source code editor"].waitForExistence(timeout: 60))
        openProjectSettings(app)
        let debug = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Debug Rust project")).firstMatch
        XCTAssertTrue(debug.waitForExistence(timeout: 15), app.debugDescription)
        debug.tap()
        try waitLine(3, in: app, timeout: 120)
        app.buttons["Add breakpoint at line 6"].tap()
        app.buttons["Continue"].tap(); try waitLine(6, in: app)
        app.buttons["Inspect debugger state"].tap()
        XCTAssertTrue(app.staticTexts["Locals"].waitForExistence(timeout: 10))
        for expected in ["Ferris 🦀", "[len=3] [1, 2, 42]", "scores: [len=2] [7, 8]"] {
            let value = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", expected)).firstMatch
            XCTAssertTrue(value.waitForExistence(timeout: 10), "Actual aggregate preview missing: \(expected)")
        }
        capture("native-debug-aggregate-locals")
        XCTAssertTrue(app.buttons["Close debugger state"].isHittable)
        app.buttons["Close debugger state"].tap()
        app.buttons["Remove breakpoint at line 6"].tap()
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["Run project"].waitForExistence(timeout: 60))
    }
    private func openProjectSettings(_ app: XCUIApplication) {
        if app.buttons["Project menu"].exists { app.buttons["Project menu"].tap() }
        if app.buttons["PROJECT"].exists { app.buttons["PROJECT"].tap(); app.buttons["Project Details & Share"].tap(); return }
        let settings = app.buttons["Project settings and share"]
        if settings.waitForExistence(timeout: 10) { settings.tap() }
    }
    private func waitLine(_ line: Int, in app: XCUIApplication, timeout: TimeInterval = 20) throws {
        let label = app.staticTexts["debugger-location"]
        let predicate = NSPredicate(format: "label CONTAINS %@", "main.rs:\(line) ·")
        let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: label)], timeout: timeout)
        XCTAssertEqual(result, .completed, "Debugger must pause at the actual source line \(line)")
        if result != .completed { capture("native-debug-failure-\(line)"); let details = XCTAttachment(string: app.debugDescription); details.lifetime = .keepAlways; add(details); throw NSError(domain: "RustDebuggerUITest", code: line) }
    }
    private func capture(_ name: String) { let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); image.name = name; image.lifetime = .keepAlways; add(image) }
}
