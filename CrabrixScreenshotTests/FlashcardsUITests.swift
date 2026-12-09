import XCTest

/// Owner feedback on 1.2.4 (8 Dec 2026): Flashcards felt unfinished. Cards flip
/// with a tap, grading moves straight on with animation, and the entry offers
/// Rust syntax and interview basics next to lesson review.
@MainActor
final class FlashcardsUITests: XCTestCase {
    private let app = XCUIApplication()

    func testDecksTapToFlipGradeAndSwipe() throws {
        continueAfterFailure = false
        app.launchArguments = ["-CrabrixTab", "learn"]
        app.launch()
        let entry = app.descendants(matching: .any)["learn-flashcards"]
        if !entry.waitForExistence(timeout: 10) {
            // Practice appears once a course is installed; a fresh simulator has none.
            let download = app.buttons["Download Rust Basics for offline use"]
            XCTAssertTrue(download.waitForExistence(timeout: 20))
            download.tap()
            let confirm = app.buttons.matching(NSPredicate(
                format: "label MATCHES %@", "^Download [0-9][0-9,. ]* (bytes|KB|MB|GB|TB)$"
            )).firstMatch
            XCTAssertTrue(confirm.waitForExistence(timeout: 10))
            confirm.tap()
        }
        XCTAssertTrue(entry.waitForExistence(timeout: 180))
        for _ in 0..<12 where !entry.isHittable { app.swipeUp() }
        entry.tap()

        let syntax = app.buttons["flashcards-deck-syntax"]
        XCTAssertTrue(syntax.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["flashcards-deck-interview"].exists)
        XCTAssertTrue(app.buttons["flashcards-deck-review"].exists)
        sleep(1)
        capture("flashcards-01-decks")

        syntax.tap()
        let question = app.descendants(matching: .any)["flashcard-question"]
        let answer = app.descendants(matching: .any)["flashcard-answer"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        let total = try XCTUnwrap(counter()?.total)
        XCTAssertEqual(counter()?.position, 1)
        capture("flashcards-02-question")

        // A tap anywhere on the card flips it, and back again.
        question.tap()
        XCTAssertTrue(answer.waitForExistence(timeout: 3))
        sleep(1)
        capture("flashcards-03-answer")
        answer.tap()
        XCTAssertTrue(question.waitForExistence(timeout: 3))

        // Grading moves straight to the next card; no separate Next step.
        app.buttons["flashcards-grade-5"].tap()
        XCTAssertTrue(waitForCounter(position: 2, total: total))

        // Swipe left: don't know. The card returns later, so the session grows by one.
        question.swipeLeft()
        XCTAssertTrue(waitForCounter(position: 3, total: total + 1))

        // Swipe right: easy.
        question.swipeRight()
        XCTAssertTrue(waitForCounter(position: 4, total: total + 1))

        let easy = app.buttons["flashcards-grade-5"]
        for _ in 0..<40 {
            guard easy.exists else { break }
            if easy.isEnabled { easy.tap() }
            usleep(300_000)
        }
        let decks = app.buttons["flashcards-decks"]
        XCTAssertTrue(decks.waitForExistence(timeout: 5))
        sleep(1)
        capture("flashcards-04-summary")

        decks.tap()
        let interview = app.buttons["flashcards-deck-interview"]
        XCTAssertTrue(interview.waitForExistence(timeout: 5))
        interview.tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        capture("flashcards-05-interview")
        question.tap()
        XCTAssertTrue(answer.waitForExistence(timeout: 3))
        sleep(1)
        capture("flashcards-06-interview-answer")

        // Ending early after one card shows the summary for that card.
        app.buttons["flashcards-grade-3"].tap()
        XCTAssertTrue(waitForCounter(position: 2, total: nil))
        app.buttons["flashcards-end"].tap()
        XCTAssertTrue(decks.waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Owner request (9 Dec 2026): Cards as its own tab next to Learn. It works
    /// without any downloaded course, because the starter decks are built in.
    func testCardsTabOpensTheDecksDirectly() throws {
        app.launchArguments = ["-CrabrixTab", "projects"]
        app.launch()
        let tab = app.tabBars.buttons["Cards"].exists ? app.tabBars.buttons["Cards"].firstMatch : app.buttons["Cards"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 20))
        tab.tap()
        let interview = app.buttons["flashcards-deck-interview"]
        XCTAssertTrue(interview.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["flashcards-deck-syntax"].exists)
        sleep(1)
        capture("cards-tab-01-decks")
        interview.tap()
        let question = app.descendants(matching: .any)["flashcard-question"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        question.tap()
        XCTAssertTrue(app.descendants(matching: .any)["flashcard-answer"].waitForExistence(timeout: 3))
        sleep(1)
        capture("cards-tab-02-answer")

        // Leaving the tab and coming back keeps the session where it was.
        let learn = app.tabBars.buttons["Learn"].exists ? app.tabBars.buttons["Learn"].firstMatch : app.buttons["Learn"].firstMatch
        learn.tap()
        tab.tap()
        XCTAssertTrue(app.descendants(matching: .any)["flashcard-answer"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)
    }

    private func counter() -> (position: Int, total: Int)? {
        let label = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+ / [0-9]+$")).firstMatch
        guard label.exists else { return nil }
        let parts = label.label.split(separator: "/").map { Int($0.trimmingCharacters(in: .whitespaces)) ?? 0 }
        return (parts[0], parts[1])
    }

    private func waitForCounter(position: Int, total: Int?) -> Bool {
        for _ in 0..<30 {
            if let value = counter(), value.position == position, total == nil || value.total == total { return true }
            usleep(100_000)
        }
        print("FLASHCARDS counter is \(String(describing: counter())), expected \(position) / \(String(describing: total))")
        return false
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
