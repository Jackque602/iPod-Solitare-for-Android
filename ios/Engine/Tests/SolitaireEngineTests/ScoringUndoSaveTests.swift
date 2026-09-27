import XCTest
@testable import SolitaireEngine

final class ScoringAndUndoTests: XCTestCase {

    func testScoringConstantsMatchTheOriginalIpodRules() {
        XCTAssertEqual(Scoring.newDeal, -52)
        XCTAssertEqual(Scoring.cardToFoundation, 5)
        XCTAssertEqual(Scoring.cardOffFoundation, -5)
        XCTAssertEqual(Scoring.winNet, 208)
    }

    func testFoundationMovesAreWorthPlusFive() throws {
        let waste = Fixtures.state(waste: .pile("AH"))
        XCTAssertEqual(try XCTUnwrap(Klondike.apply(waste, .wasteToFoundation(foundation: 0))).scoreDelta, 5)

        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("AS")
        let fromTableau = Fixtures.state(tableau: tableau)
        XCTAssertEqual(
            try XCTUnwrap(Klondike.apply(fromTableau, .tableauToFoundation(column: 0, foundation: 0))).scoreDelta,
            5
        )
    }

    func testNonFoundationMovesAreWorthNothing() throws {
        let s = Fixtures.state(stock: .pile("2s"), drawMode: .drawOne)
        XCTAssertEqual(try XCTUnwrap(Klondike.apply(s, .draw)).scoreDelta, 0)
    }

    func testGameScoreIsBuyInPlusFoundationEarnings() {
        let s = Fixtures.state(foundations: [.pile("AS 2S"), .pile("AH"), [], []])
        XCTAssertEqual(Scoring.gameScore(s), -52 + 3 * 5)
        XCTAssertEqual(Scoring.gameScore(Fixtures.state()), -52)
    }

    func testUndoRestoresStateAndScoreExactly() throws {
        let game = KlondikeGame.newDeal(seed: 7, drawMode: .drawOne)
        let initial = game.state

        let result = try XCTUnwrap(game.tryMove(.draw))
        XCTAssertEqual(result.state.moveCount, 1)
        XCTAssertEqual(game.undo(), 0)
        XCTAssertEqual(game.state, initial)
        XCTAssertNil(game.undo(), "nothing left to undo")
    }

    func testUndoOfAFoundationMoveRefundsTheFiveDollars() throws {
        let game = KlondikeGame.newDeal(seed: 7, drawMode: .drawOne)
        var foundFoundationMove = false
        for _ in 0..<500 where !foundFoundationMove {
            let moves = Klondike.legalMoves(game.state)
            guard !moves.isEmpty else { break }
            let preferred = moves.first {
                if case .wasteToFoundation = $0 { return true }
                if case .tableauToFoundation = $0 { return true }
                return false
            }
            let result = game.tryMove(preferred ?? moves[0])
            if result?.scoreDelta == 5 {
                XCTAssertEqual(game.undo(), -5, "undoing a foundation move must refund exactly $5")
                foundFoundationMove = true
            }
        }
        XCTAssertTrue(foundFoundationMove, "expected to reach at least one foundation move")
    }

    func testALongRandomGameUndoneToTheStartRestoresEverything() {
        let game = KlondikeGame.newDeal(seed: 42, drawMode: .drawThree)
        let initial = game.state
        var rng = SeededRng(seed: 1234)
        var bankDelta = 0
        var played = 0

        for _ in 0..<120 {
            let moves = Klondike.legalMoves(game.state)
            guard !moves.isEmpty else { continue }
            if let result = game.tryMove(moves[rng.nextInt(moves.count)]) {
                bankDelta += result.scoreDelta
                played += 1
            }
        }
        XCTAssertGreaterThan(played, 0)

        while game.canUndo {
            bankDelta += game.undo() ?? 0
        }
        XCTAssertEqual(game.state, initial, "undoing everything must restore the deal exactly")
        XCTAssertEqual(bankDelta, 0, "undo must refund every score change exactly")
        XCTAssertEqual(game.state.moveCount, 0)
        XCTAssertTrue(game.moves.isEmpty)
    }

    func testRestartDealReproducesTheIdenticalDealForTheSameSeed() {
        XCTAssertEqual(
            KlondikeGame.newDeal(seed: 555, drawMode: .drawOne).state,
            KlondikeGame.newDeal(seed: 555, drawMode: .drawOne).state
        )
    }
}

final class AutoCompleteWinTests: XCTestCase {

    func testAutoCompleteRequiresEmptyStockAndWasteAndNoHiddenCards() {
        XCTAssertTrue(Klondike.isAutoCompleteAvailable(Fixtures.allFaceUpFullDeck()))

        var withStock = Fixtures.allFaceUpFullDeck()
        withStock.stock = .pile("2s")
        XCTAssertFalse(Klondike.isAutoCompleteAvailable(withStock))

        var withWaste = Fixtures.allFaceUpFullDeck()
        withWaste.waste = .pile("2S")
        XCTAssertFalse(Klondike.isAutoCompleteAvailable(withWaste))

        var hidden = Fixtures.allFaceUpFullDeck()
        hidden.tableau[0][0] = hidden.tableau[0][0].withFaceUp(false)
        XCTAssertFalse(Klondike.isAutoCompleteAvailable(hidden))
    }

    func testAutoCompletePlaysTheWholeGameAndACompletedGameNetsPlus208() throws {
        var current = Fixtures.allFaceUpFullDeck()
        var earned = 0
        var steps = 0
        while !current.isWon {
            let move = try XCTUnwrap(
                Klondike.nextAutoCompleteMove(current), "auto-complete must always find a move"
            )
            let result = try XCTUnwrap(Klondike.apply(current, move))
            earned += result.scoreDelta
            current = result.state
            steps += 1
            XCTAssertLessThanOrEqual(steps, 52, "auto-complete must finish in 52 moves")
        }
        XCTAssertEqual(steps, 52)
        XCTAssertEqual(earned, 52 * Scoring.cardToFoundation)
        XCTAssertEqual(Scoring.newDeal + earned, Scoring.winNet, "a completed game always nets +208")
        XCTAssertTrue(current.foundations.allSatisfy { $0.count == 13 })
    }

    func testAutoCompletePlaysLowCardsBeforeHighOnes() throws {
        let state = Fixtures.allFaceUpFullDeck()
        let move = try XCTUnwrap(Klondike.nextAutoCompleteMove(state))
        guard case let .tableauToFoundation(column, _) = move else {
            return XCTFail("expected a tableau-to-foundation move")
        }
        XCTAssertEqual(state.tableau[column].last?.rank, .ace)
    }

    func testFinishedGameOffersNoAutoComplete() {
        var current = Fixtures.allFaceUpFullDeck()
        while !current.isWon {
            current = Klondike.apply(current, Klondike.nextAutoCompleteMove(current)!)!.state
        }
        XCTAssertFalse(Klondike.isAutoCompleteAvailable(current))
        XCTAssertNil(Klondike.nextAutoCompleteMove(current))
    }
}

final class SavedGameTests: XCTestCase {

    private func playedGame(seed: Int64 = 42, moves: Int = 60) -> KlondikeGame {
        let game = KlondikeGame.newDeal(seed: seed, drawMode: .drawThree)
        var rng = SeededRng(seed: seed)
        for _ in 0..<moves {
            let legal = Klondike.legalMoves(game.state)
            if !legal.isEmpty { game.tryMove(legal[rng.nextInt(legal.count)]) }
        }
        return game
    }

    func testSaveAndRestoreReproduceTheExactPosition() throws {
        let game = playedGame()
        let saved = game.toSavedGame(elapsedSeconds: 321)
        let restored = try XCTUnwrap(KlondikeGame.restore(saved))
        XCTAssertEqual(restored.state, game.state)
        XCTAssertEqual(restored.moves, game.moves)
        XCTAssertEqual(saved.elapsedSeconds, 321)
    }

    func testRestoredGamesKeepTheirUndoHistory() throws {
        let game = playedGame()
        let restored = try XCTUnwrap(KlondikeGame.restore(game.toSavedGame(elapsedSeconds: 0)))
        var undone = 0
        while restored.canUndo {
            _ = restored.undo()
            undone += 1
        }
        XCTAssertEqual(undone, game.moves.count, "every replayed move must be undoable")
        XCTAssertEqual(restored.state, Dealer.deal(seed: 42, drawMode: .drawThree))
    }

    func testCodecRoundtripsThroughJson() throws {
        let saved = playedGame().toSavedGame(elapsedSeconds: 77)
        let decoded = try XCTUnwrap(SavedGameCodec.decode(SavedGameCodec.encode(saved)))
        XCTAssertEqual(decoded, saved)
    }

    func testCorruptSavesDecodeToNilInsteadOfCrashing() {
        XCTAssertNil(SavedGameCodec.decode(""))
        XCTAssertNil(SavedGameCodec.decode("not json"))
        XCTAssertNil(SavedGameCodec.decode(#"{"seed": "oops"}"#))
        XCTAssertNil(SavedGameCodec.decode(#"{"seed":1,"drawMode":"DRAW_ONE","moves":[{"t":"nope"}]}"#))
    }

    func testASaveWithIllegalMovesFailsRestoreCleanly() {
        let saved = SavedGame(
            seed: 1, drawMode: .drawOne, moves: [.wasteToFoundation(foundation: 0)]
        )
        XCTAssertNil(KlondikeGame.restore(saved))
    }

    func testRestoreIsDeterministicAcrossManyRandomGames() throws {
        for seed: Int64 in 1...10 {
            let game = playedGame(seed: seed, moves: 40)
            let restored = try XCTUnwrap(KlondikeGame.restore(game.toSavedGame(elapsedSeconds: 0)))
            XCTAssertEqual(restored.state, game.state, "seed \(seed) replay diverged")
        }
    }

    func testSavesAreCompact() {
        let text = SavedGameCodec.encode(playedGame(moves: 100).toSavedGame(elapsedSeconds: 0))
        XCTAssertLessThan(text.count, 8000, "move-log saves should stay small, was \(text.count)")
    }
}
