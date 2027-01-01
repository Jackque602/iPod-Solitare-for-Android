import XCTest
@testable import SolitaireEngine

/// The twin of the Kotlin `CardArtTest`. The two decks have to be the
/// same deck, so the same facts are pinned on both sides.
final class CardArtTests: XCTestCase {

    func testEveryNumberCardCarriesExactlyItsRankInPips() {
        for rank in Rank.allCases where !CardArt.isCourt(rank) {
            XCTAssertEqual(
                CardArt.pips(rank).count, rank.value,
                "\(rank) should have \(rank.value) pips"
            )
        }
    }

    func testCourtCardsCarryAPortraitInsteadOfPips() {
        for rank in [Rank.jack, .queen, .king] {
            XCTAssertTrue(CardArt.isCourt(rank))
            XCTAssertTrue(CardArt.pips(rank).isEmpty, "\(rank) should have no pips")
            XCTAssertFalse(CardArt.court(rank).isEmpty, "\(rank) should have a portrait")
        }
        for rank in Rank.allCases where !CardArt.isCourt(rank) {
            XCTAssertTrue(CardArt.court(rank).isEmpty, "\(rank) should have no portrait")
        }
    }

    func testTheAceIsOnePipInTheMiddleOfTheCard() {
        XCTAssertEqual(CardArt.pips(.ace), [CardArt.Pip(x: 0.5, y: 0.5)])
        XCTAssertGreaterThan(CardArt.acePipScale, CardArt.pipScale)
    }

    func testTheFourSitsInTheCornersAndTheSixFillsBothColumns() {
        let four = CardArt.pips(.four)
        XCTAssertEqual(Set(four.map(\.x)), [CardArt.leftColumn, CardArt.rightColumn])
        XCTAssertEqual(Set(four.map(\.y)).count, 2)

        let six = CardArt.pips(.six)
        XCTAssertEqual(Set(six.map(\.x)), [CardArt.leftColumn, CardArt.rightColumn])
        XCTAssertEqual(Set(six.map(\.y)).count, 3)
    }

    func testTheNineIsFourDownEachSideWithOneInTheMiddle() {
        let nine = CardArt.pips(.nine)
        XCTAssertEqual(nine.filter { $0.x == CardArt.leftColumn }.count, 4)
        XCTAssertEqual(nine.filter { $0.x == CardArt.rightColumn }.count, 4)
        XCTAssertEqual(nine.filter { $0.x == CardArt.centreColumn }.map(\.y), [0.5])
    }

    func testTheLowerHalfOfEveryCardIsMirrored() {
        for rank in Rank.allCases {
            for pip in CardArt.pips(rank) {
                XCTAssertEqual(pip.upsideDown, pip.y > 0.5, "\(rank) pip at \(pip.y)")
            }
        }
    }

    /// The layouts are duplicated in Kotlin, so the numbers themselves
    /// are asserted here rather than just their shape: if either side is
    /// edited alone, one of these two suites goes red.
    func testTheLayoutsMatchTheKotlinEngine() {
        XCTAssertEqual(CardArt.leftColumn, 0.30)
        XCTAssertEqual(CardArt.centreColumn, 0.50)
        XCTAssertEqual(CardArt.rightColumn, 0.70)
        XCTAssertEqual(CardArt.pipScale, 0.20)
        XCTAssertEqual(CardArt.acePipScale, 0.46)
        XCTAssertEqual(CardArt.cornerRankScale, 0.26)
        XCTAssertEqual(CardArt.cornerPipScale, 0.22)
        XCTAssertEqual(CardArt.cornerX, 0.07)
        XCTAssertEqual(CardArt.cornerY, 0.03)

        // The nine's four rows, which are its own spacing.
        let rows = Set(CardArt.pips(.nine).filter { $0.x == CardArt.leftColumn }.map(\.y))
        XCTAssertEqual(rows.sorted(), [0.19, 0.39, 0.61, 0.81])

        // And the court figures, by piece count.
        XCTAssertEqual(CardArt.court(.king).count, 11)
        XCTAssertEqual(CardArt.court(.queen).count, 13)
        XCTAssertEqual(CardArt.court(.jack).count, 11)
    }

    func testAllArtworkStaysInsideTheCard() {
        func inside(_ v: CGFloat, _ what: String) {
            XCTAssertTrue((0...1).contains(v), "\(what) is off the card at \(v)")
        }
        for rank in Rank.allCases {
            for pip in CardArt.pips(rank) {
                inside(pip.x, "\(rank) pip x")
                inside(pip.y, "\(rank) pip y")
            }
            for shape in CardArt.court(rank) {
                switch shape {
                case let .rect(x, y, _, height, _, _):
                    inside(x, "\(rank) rect")
                    inside(y + height, "\(rank) rect bottom")
                case let .ellipse(cx, cy, rx, ry, _, _):
                    inside(cx - rx, "\(rank) ellipse left")
                    inside(cy + ry, "\(rank) ellipse bottom")
                case let .polygon(points, _, _):
                    for point in points {
                        inside(point.x, "\(rank) polygon x")
                        inside(point.y, "\(rank) polygon y")
                    }
                }
            }
        }
    }
}
