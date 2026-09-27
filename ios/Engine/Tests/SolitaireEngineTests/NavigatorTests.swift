import XCTest
@testable import SolitaireEngine

final class NavigatorTests: XCTestCase {

    private let dealt = Dealer.deal(seed: 1, drawMode: .drawOne)

    func testHorizontalMovementWrapsWithinEachRow() {
        // Top row: foundations 0-3, then stock, then waste.
        var c = Cursor(zone: .foundation, index: 0)
        for _ in 0..<3 { c = Navigator.move(dealt, c, .right) }
        XCTAssertEqual(c, Cursor(zone: .foundation, index: 3))
        c = Navigator.move(dealt, c, .right)
        XCTAssertEqual(c.zone, .stock)
        c = Navigator.move(dealt, c, .right)
        XCTAssertEqual(c.zone, .waste)
        c = Navigator.move(dealt, c, .right)
        XCTAssertEqual(c, Cursor(zone: .foundation, index: 0), "wraps back to the first foundation")
        c = Navigator.move(dealt, c, .left)
        XCTAssertEqual(c.zone, .waste)

        var t = Cursor(zone: .tableau, index: 6)
        t = Navigator.move(dealt, t, .right)
        XCTAssertEqual(t, Cursor(zone: .tableau, index: 0))
    }

    func testVerticalMovementKeepsColumnsAligned() {
        XCTAssertEqual(Navigator.move(dealt, Cursor(zone: .stock), .down), Cursor(zone: .tableau, index: 5))
        XCTAssertEqual(Navigator.move(dealt, Cursor(zone: .waste), .down), Cursor(zone: .tableau, index: 6))
        XCTAssertEqual(
            Navigator.move(dealt, Cursor(zone: .foundation, index: 2), .down),
            Cursor(zone: .tableau, index: 2)
        )
        XCTAssertEqual(
            Navigator.move(dealt, Cursor(zone: .tableau, index: 0), .up),
            Cursor(zone: .foundation, index: 0)
        )
        XCTAssertEqual(Navigator.move(dealt, Cursor(zone: .tableau, index: 4), .up).zone, .stock)
        XCTAssertEqual(Navigator.move(dealt, Cursor(zone: .tableau, index: 6), .up).zone, .waste)
    }

    func testUpExtendsTheSelectedRunBeforeLeavingTheTableau() {
        var tableau: [[Card]] = Array(repeating: .pile("KS"), count: 7)
        tableau[3] = .pile("2c 9H 8S 7D")
        let s = Fixtures.state(tableau: tableau)

        XCTAssertEqual(Navigator.maxDepth(s, column: 3), 2)
        var c = Cursor(zone: .tableau, index: 3)
        c = Navigator.move(s, c, .up)
        XCTAssertEqual(c.depth, 1)
        c = Navigator.move(s, c, .up)
        XCTAssertEqual(c.depth, 2)
        c = Navigator.move(s, c, .up)
        XCTAssertNotEqual(c.zone, .tableau, "past the run top the cursor leaves the tableau")

        let down = Navigator.move(s, Cursor(zone: .tableau, index: 3, depth: 2), .down)
        XCTAssertEqual(down.depth, 1)
    }

    func testFaceDownCardsLimitTheMovableRun() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("2c 5h 8S 7D")
        let s = Fixtures.state(tableau: tableau)
        XCTAssertEqual(Navigator.faceUpRunLength(s, column: 0), 2)
        XCTAssertEqual(Navigator.maxDepth(s, column: 0), 1, "only 8S 7D can be picked up")
    }

    func testBrokenSequencesLimitTheMovableRun() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9H 8S 4D")
        // 4D on 8S is not a run; only the 4D can move.
        XCTAssertEqual(Navigator.faceUpRunLength(Fixtures.state(tableau: tableau), column: 0), 1)
    }

    func testActivatingTheStockDrawsOrRecycles() {
        XCTAssertEqual(Navigator.activate(dealt, Cursor(zone: .stock), nil).move, .draw)
        XCTAssertEqual(
            Navigator.activate(Fixtures.state(waste: .pile("2S")), Cursor(zone: .stock), nil).move,
            .recycle
        )
        XCTAssertNil(Navigator.activate(Fixtures.state(), Cursor(zone: .stock), nil).move)
    }

    func testSelectThenDropPlaysALegalMove() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9C")
        let s = Fixtures.state(waste: .pile("8H"), tableau: tableau)

        let selection = try XCTUnwrap(Navigator.activate(s, Cursor(zone: .waste), nil).selection)
        let dropped = Navigator.activate(s, Cursor(zone: .tableau, index: 0), selection)
        XCTAssertEqual(dropped.move, .wasteToTableau(column: 0))
        XCTAssertTrue(Klondike.isLegal(s, try XCTUnwrap(dropped.move)))
    }

    func testActivatingTheSourceAgainClearsTheSelection() throws {
        let s = Fixtures.state(waste: .pile("8H"))
        let selection = try XCTUnwrap(Navigator.activate(s, Cursor(zone: .waste), nil).selection)
        let again = Navigator.activate(s, Cursor(zone: .waste), selection)
        XCTAssertNil(again.move)
        XCTAssertNil(again.selection)
    }

    func testIllegalDropOnAnotherPileReselectsItInstead() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("TC")
        let s = Fixtures.state(waste: .pile("8H"), tableau: tableau)

        let selection = try XCTUnwrap(Navigator.activate(s, Cursor(zone: .waste), nil).selection)
        let result = Navigator.activate(s, Cursor(zone: .tableau, index: 0), selection)
        XCTAssertNil(result.move)
        XCTAssertEqual(result.selection, Selection(zone: .tableau, index: 0, cardIndex: 0))
    }

    func testDepthSelectionPicksUpAWholeRun() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9H 8S 7D")
        tableau[1] = .pile("TC")
        let s = Fixtures.state(tableau: tableau)

        let cursor = Cursor(zone: .tableau, index: 0, depth: 2)
        let selection = try XCTUnwrap(Navigator.activate(s, cursor, nil).selection)
        XCTAssertEqual(selection.cardIndex, 0, "depth 2 selects down to the 9H")
        let drop = Navigator.activate(s, Cursor(zone: .tableau, index: 1), selection)
        XCTAssertEqual(drop.move, .tableauToTableau(fromColumn: 0, cardIndex: 0, toColumn: 1))
    }

    func testAutoFoundationShortcutFindsAHomeForTheTopCard() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("AS")
        let s = Fixtures.state(waste: .pile("AH"), tableau: tableau)
        XCTAssertEqual(
            Navigator.autoFoundationMove(s, Cursor(zone: .waste)),
            .wasteToFoundation(foundation: 0)
        )
        XCTAssertEqual(
            Navigator.autoFoundationMove(s, Cursor(zone: .tableau, index: 0)),
            .tableauToFoundation(column: 0, foundation: 0)
        )
        XCTAssertNil(Navigator.autoFoundationMove(s, Cursor(zone: .tableau, index: 1)))
    }

    func testClampFixesACursorWhoseColumnShrank() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("7D")
        XCTAssertEqual(
            Navigator.clamp(Fixtures.state(tableau: tableau), Cursor(zone: .tableau, index: 0, depth: 2)),
            Cursor(zone: .tableau, index: 0, depth: 0)
        )
    }

    func testStaleSelectionsAreDropped() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("7D")
        let s = Fixtures.state(foundations: [.pile("AS"), [], [], []], tableau: tableau)

        XCTAssertNil(Navigator.sanitize(s, Selection(zone: .tableau, index: 0, cardIndex: 4)))
        XCTAssertNil(Navigator.sanitize(s, Selection(zone: .waste)))
        XCTAssertNil(Navigator.sanitize(s, Selection(zone: .foundation, index: 1)))
        XCTAssertNil(Navigator.sanitize(s, Selection(zone: .stock)))
        XCTAssertEqual(
            Navigator.sanitize(s, Selection(zone: .foundation, index: 0)),
            Selection(zone: .foundation, index: 0)
        )
        XCTAssertEqual(
            Navigator.sanitize(s, Selection(zone: .tableau, index: 0, cardIndex: 0)),
            Selection(zone: .tableau, index: 0, cardIndex: 0)
        )
    }
}

final class MoveDescriberTests: XCTestCase {

    func testDescribesTheMovingCardAndItsDestination() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9C 8D")
        let s = Fixtures.state(
            waste: .pile("8H"),
            foundations: [.pile("AS"), [], [], []],
            tableau: tableau
        )
        XCTAssertEqual(MoveDescriber.describe(s, .draw), "Draw from the stock")
        XCTAssertEqual(MoveDescriber.describe(s, .recycle), "Turn the waste over")
        XCTAssertEqual(MoveDescriber.describe(s, .wasteToFoundation(foundation: 0)), "8\u{2665} to the foundation")
        XCTAssertEqual(MoveDescriber.describe(s, .wasteToTableau(column: 2)), "8\u{2665} to column 3")
        XCTAssertEqual(
            MoveDescriber.describe(s, .tableauToFoundation(column: 0, foundation: 1)),
            "8\u{2666} to the foundation"
        )
        XCTAssertEqual(
            MoveDescriber.describe(s, .foundationToTableau(foundation: 0, column: 0)),
            "A\u{2660} back to column 1"
        )
        XCTAssertEqual(
            MoveDescriber.describe(s, .tableauToTableau(fromColumn: 0, cardIndex: 1, toColumn: 1)),
            "8\u{2666} to column 2"
        )
    }
}
