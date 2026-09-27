import XCTest
@testable import SolitaireEngine

final class KlondikeRulesTests: XCTestCase {

    // MARK: placement rules

    func testOnlyKingsMayOccupyAnEmptyTableauColumn() {
        XCTAssertTrue(Klondike.canPlaceOnTableau(Card.from(code: "KS")!, []))
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "QS")!, []))
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "AS")!, []))
    }

    func testTableauStackingMustDescendAndAlternateColors() {
        let blackNine = [Card].pile("9S")
        XCTAssertTrue(Klondike.canPlaceOnTableau(Card.from(code: "8H")!, blackNine))
        XCTAssertTrue(Klondike.canPlaceOnTableau(Card.from(code: "8D")!, blackNine))
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "8S")!, blackNine), "same color")
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "8C")!, blackNine), "same color")
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "7H")!, blackNine), "skips a rank")
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "TH")!, blackNine), "ascends")
    }

    func testCardsCannotBePlacedOnAFaceDownCard() {
        XCTAssertFalse(Klondike.canPlaceOnTableau(Card.from(code: "8H")!, .pile("9s")))
    }

    func testFoundationsBuildAceToKingInASingleSuit() {
        XCTAssertTrue(Klondike.canPlaceOnFoundation(Card.from(code: "AH")!, []))
        XCTAssertFalse(Klondike.canPlaceOnFoundation(Card.from(code: "2H")!, []))
        XCTAssertTrue(Klondike.canPlaceOnFoundation(Card.from(code: "2H")!, .pile("AH")))
        XCTAssertFalse(Klondike.canPlaceOnFoundation(Card.from(code: "2S")!, .pile("AH")), "wrong suit")
        XCTAssertFalse(Klondike.canPlaceOnFoundation(Card.from(code: "3H")!, .pile("AH")), "skips a rank")
    }

    // MARK: draw & recycle

    func testDrawOneMovesASingleCardToTheWasteFaceUp() throws {
        let s = Fixtures.state(stock: .pile("2s 3s 4s"), drawMode: .drawOne)
        let result = try XCTUnwrap(Klondike.apply(s, .draw))
        XCTAssertEqual(result.state.stock, .pile("2s 3s"))
        XCTAssertEqual(result.state.waste, .pile("4S"))
        XCTAssertEqual(result.state.moveCount, 1)
        XCTAssertEqual(result.scoreDelta, 0)
    }

    func testDrawThreeMovesUpToThreeCardsKeepingDrawOrder() throws {
        let s = Fixtures.state(stock: .pile("2s 3s 4s 5s"), drawMode: .drawThree)
        let first = try XCTUnwrap(Klondike.apply(s, .draw))
        XCTAssertEqual(first.state.stock, .pile("2s"))
        // 5s was on top of the stock so it is drawn first and buried deepest.
        XCTAssertEqual(first.state.waste, .pile("5S 4S 3S"))

        let second = try XCTUnwrap(Klondike.apply(first.state, .draw))
        XCTAssertEqual(second.state.waste, .pile("5S 4S 3S 2S"))
        XCTAssertTrue(second.state.stock.isEmpty)
    }

    func testDrawFromEmptyStockIsIllegal() {
        XCTAssertNil(Klondike.apply(Fixtures.state(waste: .pile("2S")), .draw))
    }

    func testRecycleFlipsTheWasteOverPreservingCycleOrder() throws {
        var current = Fixtures.state(stock: .pile("2s 3s 4s"), drawMode: .drawOne)
        var firstPass: [Card] = []
        for _ in 0..<3 {
            current = try XCTUnwrap(Klondike.apply(current, .draw)).state
            firstPass.append(current.waste.last!)
        }
        current = try XCTUnwrap(Klondike.apply(current, .recycle)).state
        XCTAssertTrue(current.waste.isEmpty)
        XCTAssertEqual(current.stock.count, 3)
        XCTAssertTrue(current.stock.allSatisfy { !$0.faceUp })

        var secondPass: [Card] = []
        for _ in 0..<3 {
            current = try XCTUnwrap(Klondike.apply(current, .draw)).state
            secondPass.append(current.waste.last!)
        }
        XCTAssertEqual(firstPass, secondPass, "cards must cycle in the same order every pass")
    }

    func testRecycleIsIllegalWhileStockRemainsOrWasteIsEmpty() {
        XCTAssertNil(Klondike.apply(
            Fixtures.state(stock: .pile("2s"), waste: .pile("3S")), .recycle
        ))
        XCTAssertNil(Klondike.apply(Fixtures.state(), .recycle))
    }

    // MARK: pile-to-pile moves

    func testWasteMovesOnlyUseTheTopCard() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9C")
        let s = Fixtures.state(waste: .pile("9S 8H"), tableau: tableau)

        let result = try XCTUnwrap(Klondike.apply(s, .wasteToTableau(column: 0)))
        XCTAssertEqual(result.state.waste, .pile("9S"))
        XCTAssertEqual(result.state.tableau[0], .pile("9C 8H"))

        // 9S under the top of the waste can never be played directly.
        XCTAssertNil(Klondike.apply(s, .wasteToTableau(column: 1)))
    }

    func testMovingATableauCardFlipsTheRevealedCard() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("2c 8H")
        tableau[1] = .pile("9C")
        let s = Fixtures.state(tableau: tableau)

        let result = try XCTUnwrap(Klondike.apply(
            s, .tableauToTableau(fromColumn: 0, cardIndex: 1, toColumn: 1)
        ))
        XCTAssertTrue(result.flippedCard)
        XCTAssertEqual(result.state.tableau[0], .pile("2C"))
        XCTAssertEqual(result.state.tableau[1], .pile("9C 8H"))
    }

    func testAMultiCardRunMovesAsAUnit() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("3d TS 9H 8S")
        tableau[1] = .pile("JH")
        let s = Fixtures.state(tableau: tableau)

        let result = try XCTUnwrap(Klondike.apply(
            s, .tableauToTableau(fromColumn: 0, cardIndex: 1, toColumn: 1)
        ))
        XCTAssertEqual(result.state.tableau[0], .pile("3D"))
        XCTAssertEqual(result.state.tableau[1], .pile("JH TS 9H 8S"))
        XCTAssertTrue(result.flippedCard)
    }

    func testFaceDownCardsCannotBeMoved() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9h 8S")
        tableau[1] = .pile("TS")
        XCTAssertNil(Klondike.apply(
            Fixtures.state(tableau: tableau),
            .tableauToTableau(fromColumn: 0, cardIndex: 0, toColumn: 1)
        ))
    }

    func testMovingToTheSameColumnIsIllegal() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("KS")
        XCTAssertNil(Klondike.apply(
            Fixtures.state(tableau: tableau),
            .tableauToTableau(fromColumn: 0, cardIndex: 0, toColumn: 0)
        ))
    }

    func testFoundationToTableauReturnsTheCardIntoPlay() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("3H")
        let s = Fixtures.state(
            foundations: [.pile("AS 2S"), [], [], []],
            tableau: tableau
        )
        let result = try XCTUnwrap(Klondike.apply(s, .foundationToTableau(foundation: 0, column: 0)))
        XCTAssertEqual(result.state.foundations[0], .pile("AS"))
        XCTAssertEqual(result.state.tableau[0], .pile("3H 2S"))
        XCTAssertEqual(result.scoreDelta, Scoring.cardOffFoundation)
    }

    func testOutOfRangeIndicesAreRejectedNotCrashing() {
        let s = Dealer.deal(seed: 1, drawMode: .drawOne)
        XCTAssertNil(Klondike.apply(s, .tableauToFoundation(column: 7, foundation: 0)))
        XCTAssertNil(Klondike.apply(s, .tableauToFoundation(column: 0, foundation: 4)))
        XCTAssertNil(Klondike.apply(s, .tableauToTableau(fromColumn: 0, cardIndex: 99, toColumn: 1)))
        XCTAssertNil(Klondike.apply(s, .foundationToTableau(foundation: -1, column: 0)))
        XCTAssertNil(Klondike.apply(s, .wasteToTableau(column: -1)))
    }

    func testWinIsDetectedOnTheFinalFoundationMove() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("KC")
        let s = Fixtures.state(
            foundations: [
                .pile("AS 2S 3S 4S 5S 6S 7S 8S 9S TS JS QS KS"),
                .pile("AH 2H 3H 4H 5H 6H 7H 8H 9H TH JH QH KH"),
                .pile("AD 2D 3D 4D 5D 6D 7D 8D 9D TD JD QD KD"),
                .pile("AC 2C 3C 4C 5C 6C 7C 8C 9C TC JC QC"),
            ],
            tableau: tableau
        )
        let result = try XCTUnwrap(Klondike.apply(s, .tableauToFoundation(column: 0, foundation: 3)))
        XCTAssertTrue(result.won)
        XCTAssertTrue(result.state.isWon)
    }
}

final class HintsTests: XCTestCase {

    func testFoundationMovesAreSuggestedFirst() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("9C 8H")
        let s = Fixtures.state(stock: .pile("2s"), waste: .pile("AH"), tableau: tableau)
        let hints = Klondike.hints(s)
        XCTAssertFalse(hints.isEmpty)
        XCTAssertEqual(hints.first, .wasteToFoundation(foundation: 0))
    }

    func testMovesThatRevealHiddenCardsOutrankWastePlays() throws {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("2c 8H")   // moving 8H reveals the hidden 2c
        tableau[1] = .pile("9C")
        tableau[2] = .pile("8D")      // 7S from the waste could go here
        let s = Fixtures.state(waste: .pile("7S"), tableau: tableau)

        let hints = Klondike.hints(s)
        let revealing = try XCTUnwrap(
            hints.firstIndex(of: .tableauToTableau(fromColumn: 0, cardIndex: 1, toColumn: 1))
        )
        let wastePlay = try XCTUnwrap(hints.firstIndex(of: .wasteToTableau(column: 2)))
        XCTAssertLessThan(revealing, wastePlay, "revealing move must be ranked above waste play")
    }

    func testPointlessFullColumnShufflesAreNotSuggested() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("8H")
        tableau[1] = .pile("9C")
        tableau[2] = .pile("9S")
        // 8H could legally move onto either black nine, but it reveals
        // nothing and frees no column that hides anything.
        let hints = Klondike.hints(Fixtures.state(tableau: tableau))
        XCTAssertFalse(hints.contains { if case .tableauToTableau = $0 { return true } else { return false } })
    }

    func testDrawIsSuggestedWhenNothingElseIsProductive() {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("KS")
        let s = Fixtures.state(stock: .pile("2s 9d"), tableau: tableau)
        XCTAssertEqual(Klondike.hints(s), [.draw])
    }

    func testACompletelyStuckGameYieldsNoHints() {
        let s = Fixtures.state(tableau: [
            .pile("KS"), .pile("KC"), .pile("QS"), .pile("QC"),
            .pile("JS"), .pile("JC"), .pile("TS"),
        ])
        XCTAssertTrue(Klondike.hints(s).isEmpty)
        XCTAssertTrue(Klondike.legalMoves(s).isEmpty)
    }
}
