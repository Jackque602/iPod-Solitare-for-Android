import XCTest
@testable import SolitaireEngine

final class CardsTests: XCTestCase {

    func testStandardDeckHas52UniqueCards() {
        let deck = Dealer.standardDeck()
        XCTAssertEqual(deck.count, 52)
        XCTAssertEqual(Set(deck.map { "\($0.rank)\($0.suit)" }).count, 52)
    }

    func testCardCodeRoundtripsForEveryCardBothFaces() {
        for suit in Suit.allCases {
            for rank in Rank.allCases {
                for faceUp in [true, false] {
                    let card = Card(rank: rank, suit: suit, faceUp: faceUp)
                    XCTAssertEqual(Card.from(code: card.code()), card)
                }
            }
        }
    }

    func testSuitLetterCaseEncodesFace() {
        XCTAssertEqual(Card.from(code: "AS")?.faceUp, true)
        XCTAssertEqual(Card.from(code: "As")?.faceUp, false)
        XCTAssertEqual(Card.from(code: "Th")?.rank, .ten)
        XCTAssertEqual(Card.from(code: "Th")?.suit, .hearts)
    }

    func testInvalidCodesAreRejected() {
        XCTAssertNil(Card.from(code: "A"))
        XCTAssertNil(Card.from(code: "XS"))
        XCTAssertNil(Card.from(code: "AX"))
        XCTAssertNil(Card.from(code: ""))
    }

    func testJsonSerializationUsesCompactCodes() throws {
        // Rank letters are canonically uppercase; the suit letter's case
        // carries the face-up flag - the exact format Android writes.
        let data = try JSONEncoder().encode([Card].pile("AS kh"))
        XCTAssertEqual(String(data: data, encoding: .utf8), #"["AS","Kh"]"#)
        let decoded = try JSONDecoder().decode([Card].self, from: data)
        XCTAssertEqual(decoded, [Card].pile("AS kh"))
    }

    func testRedSuitsAreHeartsAndDiamonds() {
        XCTAssertTrue(Suit.hearts.isRed)
        XCTAssertTrue(Suit.diamonds.isRed)
        XCTAssertFalse(Suit.spades.isRed)
        XCTAssertFalse(Suit.clubs.isRed)
    }
}

final class DealerTests: XCTestCase {

    func testSameSeedAlwaysDealsTheSameGame() {
        for seed: Int64 in [0, 1, 42, -7, Int64.max] {
            XCTAssertEqual(
                Dealer.deal(seed: seed, drawMode: .drawOne),
                Dealer.deal(seed: seed, drawMode: .drawOne)
            )
            XCTAssertEqual(Dealer.shuffledDeck(seed: seed), Dealer.shuffledDeck(seed: seed))
        }
    }

    func testDifferentSeedsDealDifferentGames() {
        XCTAssertNotEqual(
            Dealer.deal(seed: 1, drawMode: .drawOne),
            Dealer.deal(seed: 2, drawMode: .drawOne)
        )
    }

    func testDealLayoutFollowsKlondikeRules() {
        let state = Dealer.deal(seed: 42, drawMode: .drawThree)
        XCTAssertEqual(state.tableau.count, 7)
        for (column, cards) in state.tableau.enumerated() {
            XCTAssertEqual(cards.count, column + 1)
            XCTAssertTrue(cards.dropLast().allSatisfy { !$0.faceUp }, "buried cards must be face down")
            XCTAssertTrue(cards.last!.faceUp, "top of each column must be face up")
        }
        XCTAssertEqual(state.stock.count, 24)
        XCTAssertTrue(state.stock.allSatisfy { !$0.faceUp })
        XCTAssertTrue(state.waste.isEmpty)
        XCTAssertTrue(state.foundations.allSatisfy(\.isEmpty))
        XCTAssertEqual(state.moveCount, 0)
        XCTAssertEqual(state.drawMode, .drawThree)
    }

    func testEveryDealtGameContainsAll52CardsExactlyOnce() {
        let state = Dealer.deal(seed: 99, drawMode: .drawOne)
        let all = state.stock + state.waste + state.foundations.flatMap { $0 } + state.tableau.flatMap { $0 }
        XCTAssertEqual(all.count, 52)
        XCTAssertEqual(Set(all.map { "\($0.rank)\($0.suit)" }).count, 52)
    }

    func testSeededRngIsStableAcrossInstances() {
        var a = SeededRng(seed: 123)
        var b = SeededRng(seed: 123)
        for _ in 0..<100 {
            XCTAssertEqual(a.nextInt(52), b.nextInt(52))
        }
    }

    /// Golden-master pin of the deal produced by seed 1, copied from the
    /// Android engine's own golden test. If this ever fails the shuffle
    /// changed incompatibly and the two platforms no longer deal the same
    /// games from a shared seed - fix the regression, do not update the
    /// expectation.
    func testSeed1MatchesTheAndroidGoldenDeal() {
        let state = Dealer.deal(seed: 1, drawMode: .drawOne)
        XCTAssertEqual(state.tableauCodes(), [
            "TD",
            "9s AD",
            "3c 8d JH",
            "5s 5c Ts 4D",
            "3s 5h 6c 4h QD",
            "9d 2h 8s Kh 9h AC",
            "7s Qs 8c 6s Js Qh 2C",
        ])
        XCTAssertEqual(
            state.stock.codes,
            "Tc 4c 7c Kd 3d 2d Jd 2s As Qc 9c 6d 7d Kc Jc 3h Ah 5d 7h Ks 4s 6h Th 8h"
        )
    }
}
