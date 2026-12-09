import CryptoKit
import XCTest
@testable import Crabrix

final class FlashcardStarterDeckTests: XCTestCase {
    private let decks: [FlashcardMode] = [.syntax, .interview]

    func testStarterDecksAreWellFormedAndStorable() throws {
        var allIDs = Set<String>()
        for mode in decks {
            let cards = FlashcardStarterDeck.cards(for: mode)
            XCTAssertGreaterThanOrEqual(cards.count, 30, mode.rawValue)
            for card in cards {
                XCTAssertTrue(allIDs.insert(card.id).inserted, "duplicate \(card.id)")
                XCTAssertEqual(card.lessonID, card.id)
                XCTAssertFalse(card.prompt.isEmpty)
                XCTAssertFalse(card.answer.isEmpty)
                XCTAssertFalse(card.lessonTitle.isEmpty)
                XCTAssertTrue(FlashcardReviewRecord(card: card, now: Date()).isValid, card.id)
            }
            // Each card has its own answer, so the session never drops a card as a duplicate.
            XCTAssertEqual(Set(cards.map(\.answer)).count, cards.count, mode.rawValue)
        }
        XCTAssertTrue(FlashcardStarterDeck.syntax.allSatisfy { $0.answerCode != nil && $0.code == nil })
        XCTAssertTrue(FlashcardStarterDeck.interview.allSatisfy { $0.answerCode == nil })
        XCTAssertTrue(FlashcardStarterDeck.cards(for: .review).isEmpty)
    }

    func testLessonCardRevisionIsUnchangedWithoutAnswerCode() throws {
        let card = Flashcard(id: "c/l/question", courseID: "c", courseTitle: "C", lessonID: "l", lessonTitle: "L",
                             kind: .question, prompt: "Q", answer: "A", code: "let x = 1;")
        let bytes = try JSONEncoder().encode(["Q", "A", "let x = 1;"])
        XCTAssertEqual(card.revision, SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined())
        let withCode = Flashcard(id: "c/l/question", courseID: "c", courseTitle: "C", lessonID: "l", lessonTitle: "L",
                                 kind: .question, prompt: "Q", answer: "A", code: "let x = 1;", answerCode: "x")
        XCTAssertNotEqual(card.revision, withCode.revision)
    }

    func testNewLearnerStartsWithTheFirstCardsInOrder() {
        let cards = FlashcardStarterDeck.syntax
        let session = FlashcardStarterDeck.session(from: cards, records: [:], now: Date())
        XCTAssertEqual(session.map(\.id), cards.prefix(FlashcardDeck.sessionSize).map(\.id))
    }

    func testDueReviewsComeFirstThenNewCards() throws {
        let cards = FlashcardStarterDeck.interview
        let now = Date()
        var records: [String: FlashcardReviewRecord] = [:]
        // The first eight cards were seen; five are due again, three are not.
        for (offset, card) in cards.prefix(8).enumerated() {
            var record = FlashcardReviewRecord(card: card, now: now.addingTimeInterval(-10 * 86_400))
            record.review(.easy, card: card, now: now.addingTimeInterval(-10 * 86_400))
            if offset >= 5 { record.mastery.dueAt = now.addingTimeInterval(86_400) }
            else { record.mastery.dueAt = now.addingTimeInterval(-Double(offset + 1) * 3_600) }
            records[card.id] = record
        }
        let session = FlashcardStarterDeck.session(from: cards, records: records, now: now)
        XCTAssertEqual(session.count, FlashcardDeck.sessionSize)
        let reviews = FlashcardDeck.sessionSize / 3
        // The most overdue reviews lead, then unseen cards continue in order.
        XCTAssertEqual(session.prefix(reviews).map(\.id), [cards[4], cards[3], cards[2], cards[1]].map(\.id))
        XCTAssertEqual(Array(session.dropFirst(reviews)).map(\.id),
                       cards.dropFirst(8).prefix(FlashcardDeck.sessionSize - reviews).map(\.id))
        XCTAssertEqual(FlashcardStarterDeck.newCount(cards, records: records), cards.count - 8)
        XCTAssertEqual(FlashcardStarterDeck.dueCount(cards, records: records, now: now), 5)
    }

    func testFinishedDeckOnlyOffersDueReviews() {
        let cards = Array(FlashcardStarterDeck.syntax.prefix(5))
        let now = Date()
        var records: [String: FlashcardReviewRecord] = [:]
        for card in cards {
            var record = FlashcardReviewRecord(card: card, now: now)
            record.review(.easy, card: card, now: now)
            records[card.id] = record
        }
        XCTAssertTrue(FlashcardStarterDeck.session(from: cards, records: records, now: now).isEmpty)
        records[cards[2].id]?.mastery.dueAt = now.addingTimeInterval(-60)
        XCTAssertEqual(FlashcardStarterDeck.session(from: cards, records: records, now: now).map(\.id), [cards[2].id])
    }
}
