import XCTest
@testable import SolitaireEngine

private func permutations<T>(_ items: [T]) -> [[T]] {
    guard items.count > 1 else { return [items] }
    var out: [[T]] = []
    for (index, head) in items.enumerated() {
        var rest = items
        rest.remove(at: index)
        out += permutations(rest).map { [head] + $0 }
    }
    return out
}

final class SolitaireSessionTests: XCTestCase {

    private let now: Int64 = 1_700_000_000_000

    private func freshSession(seed: Int64 = 1) -> SolitaireSession {
        SolitaireSession.start(
            stats: Statistics(), savedGame: nil, newSeed: seed,
            drawMode: .drawOne, timestampMillis: now
        )
    }

    func testStartingASessionWithNoSaveChargesTheBuyIn() {
        let session = freshSession()
        XCTAssertEqual(session.bank, -52)
        XCTAssertEqual(session.stats.gamesStarted, 1)
    }

    func testRestoringASaveDoesNotChargeAnotherBuyIn() {
        let original = freshSession()
        original.tryMove(.draw, timestampMillis: now)
        original.tick()

        let restored = SolitaireSession.start(
            stats: original.stats, savedGame: original.toSavedGame(),
            newSeed: 999, drawMode: .drawOne, timestampMillis: now + 10_000
        )
        XCTAssertEqual(restored.bank, -52, "restore must not deduct another $52")
        XCTAssertEqual(restored.stats.gamesStarted, 1)
        XCTAssertEqual(restored.state, original.state)
        XCTAssertEqual(restored.elapsedSeconds, 1)
        XCTAssertTrue(restored.canUndo, "undo history survives restore")
    }

    func testACorruptSaveFallsBackToAFreshDealWithBuyIn() {
        let bad = SavedGame(seed: 1, drawMode: .drawOne, moves: [.wasteToFoundation(foundation: 0)])
        let session = SolitaireSession.start(
            stats: Statistics(), savedGame: bad, newSeed: 5,
            drawMode: .drawThree, timestampMillis: now
        )
        XCTAssertEqual(session.bank, -52)
        XCTAssertEqual(session.state.seed, 5)
    }

    func testNewDealMidGameRecordsALossAndChargesAgain() {
        let session = freshSession()
        session.tryMove(.draw, timestampMillis: now)
        session.newDeal(seed: 2, drawMode: .drawOne, timestampMillis: now)
        XCTAssertEqual(session.bank, -104)
        XCTAssertEqual(session.stats.losses, 1)
        XCTAssertEqual(session.stats.gamesStarted, 2)
        XCTAssertEqual(session.state.seed, 2)
    }

    func testAbandoningWithoutASingleMoveIsNotALossButStillCosts() {
        let session = freshSession()
        session.newDeal(seed: 2, drawMode: .drawOne, timestampMillis: now)
        XCTAssertEqual(session.bank, -104)
        XCTAssertEqual(session.stats.losses, 0)
    }

    func testRestartDealReusesTheSeedAndRecharges() {
        let session = freshSession(seed: 7)
        let initial = session.state
        session.tryMove(.draw, timestampMillis: now)
        session.restartDeal(timestampMillis: now)
        XCTAssertEqual(session.state, initial, "restart must reproduce the identical deal")
        XCTAssertEqual(session.bank, -104, "restarting counts as a new deal")
        XCTAssertEqual(session.stats.losses, 1)
    }

    func testWinningNetsExactly208AndIsRecordedOnce() {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        XCTAssertTrue(session.isAutoCompleteAvailable)

        XCTAssertEqual(session.autoCompleteAll(timestampMillis: now), 52)
        XCTAssertTrue(session.isWon)
        XCTAssertEqual(session.bank, Int64(Scoring.winNet), "-52 buy-in + 52 x $5 = +$208")
        XCTAssertEqual(session.stats.wins, 1)
        XCTAssertEqual(session.stats.currentWinStreak, 1)
        XCTAssertEqual(session.stats.history.count, 1)
        XCTAssertEqual(session.stats.history.first?.gameScore, Scoring.winNet)

        // Starting the next deal must NOT record a loss for the won game.
        session.newDeal(seed: 2, drawMode: .drawOne, timestampMillis: now)
        XCTAssertEqual(session.stats.losses, 0)
        XCTAssertEqual(session.stats.wins, 1)
    }

    func testMovesAfterTheWinAreRejected() {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now)
        XCTAssertNil(session.tryMove(.draw, timestampMillis: now))
        XCTAssertFalse(session.undo(), "a settled win cannot be undone away")
    }

    func testHintsCycleThroughTheProductiveMoves() throws {
        let session = freshSession()
        let first = try XCTUnwrap(session.nextHint(), "a fresh deal always has at least a draw hint")
        var seen: Set<Move> = [first]
        for _ in 0..<10 {
            if let hint = session.nextHint() { seen.insert(hint) }
        }
        for hint in seen {
            XCTAssertTrue(Klondike.isLegal(session.state, hint))
        }
    }

    func testTickCountsSecondsOnlyWhilePlaying() {
        let session = freshSession()
        session.tick()
        session.tick()
        XCTAssertEqual(session.elapsedSeconds, 2)

        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now)
        let atWin = session.elapsedSeconds
        session.tick()
        XCTAssertEqual(session.elapsedSeconds, atWin, "timer freezes after the win")
    }

    func testStatisticsImportReplacesBankAndHistory() {
        let session = freshSession()
        session.importStatistics(Statistics(wins: 2, bank: 416, highestBank: 500))
        XCTAssertEqual(session.bank, 416)
        XCTAssertEqual(session.stats.wins, 2)
    }
}

final class AchievementsTests: XCTestCase {

    private let now: Int64 = 1_700_000_000_000

    private func freshSession() -> SolitaireSession {
        SolitaireSession.start(
            stats: Statistics(), savedGame: nil, newSeed: 1,
            drawMode: .drawOne, timestampMillis: now
        )
    }

    // MARK: king arrangement detection

    func testKingPatternsRequireAllFourKingsFaceUpInTheExactColumns() {
        XCTAssertEqual(
            Achievements.kingPatterns(at: Fixtures.allFaceUpFullDeck(columns: [0, 1, 2, 3])),
            [.kingsWest]
        )
        XCTAssertEqual(
            Achievements.kingPatterns(at: Fixtures.allFaceUpFullDeck(columns: [3, 4, 5, 6])),
            [.kingsEast]
        )
        XCTAssertEqual(
            Achievements.kingPatterns(at: Fixtures.allFaceUpFullDeck(columns: [0, 2, 4, 6])),
            [.kingsProcession]
        )
        XCTAssertTrue(
            Achievements.kingPatterns(at: Fixtures.allFaceUpFullDeck(columns: [0, 1, 2, 4])).isEmpty
        )
    }

    func testFaceDownOrMissingKingsDoNotCount() {
        var faceDown: [[Card]] = Array(repeating: [], count: 7)
        faceDown[0] = .pile("Ks")
        faceDown[1] = .pile("KH")
        faceDown[2] = .pile("KD")
        faceDown[3] = .pile("KC")
        XCTAssertTrue(
            Achievements.kingPatterns(at: Fixtures.state(tableau: faceDown)).isEmpty,
            "a face-down king must not count"
        )

        var threeKings: [[Card]] = Array(repeating: [], count: 7)
        threeKings[0] = .pile("KS")
        threeKings[1] = .pile("KH")
        threeKings[2] = .pile("KD")
        XCTAssertTrue(
            Achievements.kingPatterns(
                at: Fixtures.state(waste: .pile("KC"), tableau: threeKings)
            ).isEmpty,
            "a king in the waste must not count"
        )
    }

    private func threeKingsPlusOne() -> GameState {
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("KS")
        tableau[1] = .pile("KH")
        tableau[2] = .pile("KD")
        tableau[4] = .pile("KC")
        return Fixtures.state(tableau: tableau)
    }

    func testATransientKingArrangementStillCountsTowardTheDeal() {
        let session = freshSession()
        session.forceStateForTest(threeKingsPlusOne())
        XCTAssertTrue(session.kingPatternsSeenForTest.isEmpty)

        // Form Kings' Court West for a moment, then break it up again.
        session.tryMove(.tableauToTableau(fromColumn: 4, cardIndex: 0, toColumn: 3), timestampMillis: now)
        session.tryMove(.tableauToTableau(fromColumn: 3, cardIndex: 0, toColumn: 4), timestampMillis: now)
        XCTAssertTrue(
            session.kingPatternsSeenForTest.contains(.kingsWest),
            "the arrangement existed during the deal, so it counts"
        )
    }

    func testSessionFlagsStayAPureFunctionOfTheSurvivingMoveLog() {
        let session = freshSession()
        var rng = SeededRng(seed: 99)
        for _ in 0..<150 {
            let legal = Klondike.legalMoves(session.state)
            if !legal.isEmpty && rng.nextInt(5) != 0 {
                session.tryMove(legal[rng.nextInt(legal.count)], timestampMillis: now)
            } else if session.canUndo {
                session.undo()
            }
        }
        XCTAssertEqual(
            session.kingPatternsSeenForTest,
            Achievements.kingPatternsSeen(
                seed: session.state.seed,
                drawMode: session.state.drawMode,
                moves: session.game.moves
            )
        )
    }

    // MARK: unlocking on wins

    func testWinningWithKingsWestUnlocksExactlyThatCourt() {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck(columns: [0, 1, 2, 3]))
        session.autoCompleteAll(timestampMillis: now)

        let achievements = session.stats.achievements
        XCTAssertTrue(achievements.isUnlocked(.kingsWest))
        XCTAssertFalse(achievements.isUnlocked(.kingsEast))
        XCTAssertFalse(achievements.isUnlocked(.kingsProcession))
        // A clean auto-complete win also never recycled.
        XCTAssertTrue(achievements.isUnlocked(.singlePass))

        XCTAssertEqual(Set(session.consumeNewlyUnlocked()), [.singlePass, .kingsWest])
        XCTAssertTrue(session.consumeNewlyUnlocked().isEmpty, "consume clears the queue")
    }

    func testEastAndProcessionUnlockFromTheirColumns() {
        let east = freshSession()
        east.forceStateForTest(Fixtures.allFaceUpFullDeck(columns: [3, 4, 5, 6]))
        east.autoCompleteAll(timestampMillis: now)
        XCTAssertTrue(east.stats.achievements.isUnlocked(.kingsEast))

        let procession = freshSession()
        procession.forceStateForTest(Fixtures.allFaceUpFullDeck(columns: [0, 2, 4, 6]))
        procession.autoCompleteAll(timestampMillis: now)
        XCTAssertTrue(procession.stats.achievements.isUnlocked(.kingsProcession))
    }

    func testAchievementsUnlockOnlyOnce() {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now)
        _ = session.consumeNewlyUnlocked()
        let firstUnlockTime = session.stats.achievements.unlockedAt(.kingsWest)

        session.newDeal(seed: 2, drawMode: .drawOne, timestampMillis: now + 1000)
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now + 2000)
        XCTAssertEqual(session.stats.achievements.unlockedAt(.kingsWest), firstUnlockTime)
        XCTAssertTrue(session.consumeNewlyUnlocked().isEmpty, "no re-announcement")
    }

    func testAWinAfterRecyclingDoesNotEarnSinglePass() {
        // Stock empty, QS on the waste, KS alone on the tableau, spades
        // built to the jack: recycle, draw it back, then finish.
        var tableau: [[Card]] = Array(repeating: [], count: 7)
        tableau[0] = .pile("KS")
        let nearWin = Fixtures.state(
            waste: .pile("QS"),
            foundations: [
                .pile("AS 2S 3S 4S 5S 6S 7S 8S 9S TS JS"),
                .pile("AH 2H 3H 4H 5H 6H 7H 8H 9H TH JH QH KH"),
                .pile("AD 2D 3D 4D 5D 6D 7D 8D 9D TD JD QD KD"),
                .pile("AC 2C 3C 4C 5C 6C 7C 8C 9C TC JC QC KC"),
            ],
            tableau: tableau
        )

        let recycled = freshSession()
        recycled.forceStateForTest(nearWin)
        XCTAssertNotNil(recycled.tryMove(.recycle, timestampMillis: now))
        XCTAssertNotNil(recycled.tryMove(.draw, timestampMillis: now))
        XCTAssertNotNil(recycled.tryMove(.wasteToFoundation(foundation: 0), timestampMillis: now))
        XCTAssertNotNil(recycled.tryMove(.tableauToFoundation(column: 0, foundation: 0), timestampMillis: now))
        XCTAssertTrue(recycled.isWon)
        XCTAssertFalse(recycled.stats.achievements.isUnlocked(.singlePass))

        // The same finish without the recycle detour earns it.
        let clean = freshSession()
        clean.forceStateForTest(nearWin)
        XCTAssertNotNil(clean.tryMove(.wasteToFoundation(foundation: 0), timestampMillis: now))
        XCTAssertNotNil(clean.tryMove(.tableauToFoundation(column: 0, foundation: 0), timestampMillis: now))
        XCTAssertTrue(clean.isWon)
        XCTAssertTrue(clean.stats.achievements.isUnlocked(.singlePass))
    }

    func testGrandTourNeedsAll24FoundationArrangementsAndTracksProgress() {
        let session = freshSession()
        let orders = permutations([0, 1, 2, 3])
        XCTAssertEqual(orders.count, 24)

        for (index, order) in orders.enumerated() {
            if index > 0 {
                session.newDeal(seed: Int64(index), drawMode: .drawOne, timestampMillis: now)
            }
            session.forceStateForTest(Fixtures.allFaceUpFullDeck(runOrder: order))
            session.autoCompleteAll(timestampMillis: now)
            XCTAssertEqual(session.stats.achievements.aceConfigurationsSeen.count, index + 1)
            XCTAssertEqual(
                session.stats.achievements.isUnlocked(.aceGrandTour), index == 23,
                "grand tour must unlock exactly on the 24th arrangement"
            )
        }
    }

    func testRepeatingTheSameArrangementDoesNotAddProgress() {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now)
        session.newDeal(seed: 2, drawMode: .drawOne, timestampMillis: now)
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now)
        XCTAssertEqual(session.stats.achievements.aceConfigurationsSeen.count, 1)
    }

    func testAbandonedDealsUnlockNothing() {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.tryMove(Klondike.nextAutoCompleteMove(session.state)!, timestampMillis: now)
        session.newDeal(seed: 5, drawMode: .drawOne, timestampMillis: now)
        XCTAssertTrue(session.stats.achievements.unlocked.isEmpty)
        XCTAssertTrue(session.stats.achievements.aceConfigurationsSeen.isEmpty)
    }

    func testTheConfigurationCatalogListsAll24OrdersGroupedByLeadingSuit() {
        let all = Achievements.allFoundationConfigurations()
        XCTAssertEqual(all.count, 24)
        XCTAssertEqual(Set(all).count, 24)
        XCTAssertTrue(all.allSatisfy { Set($0) == Set("SHDC") })
        XCTAssertEqual(all.first, "SHDC")
        XCTAssertEqual(
            stride(from: 0, to: 24, by: 6).map { all[$0].first! },
            ["S", "H", "D", "C"]
        )

        // Every code a win can produce is present in the catalog.
        var current = Fixtures.allFaceUpFullDeck()
        while !current.isWon {
            current = Klondike.apply(current, Klondike.nextAutoCompleteMove(current)!)!.state
        }
        XCTAssertTrue(all.contains(Achievements.foundationConfiguration(current)!))
    }

    func testAchievementStateRoundtripsThroughStatisticsJson() throws {
        let session = freshSession()
        session.forceStateForTest(Fixtures.allFaceUpFullDeck())
        session.autoCompleteAll(timestampMillis: now)
        let decoded = try XCTUnwrap(StatisticsCodec.decode(StatisticsCodec.encode(session.stats)))
        XCTAssertEqual(decoded.achievements, session.stats.achievements)
    }

    func testOldStatisticsFilesWithoutAchievementsStillDecode() throws {
        let stats = try XCTUnwrap(StatisticsCodec.decode(#"{"version":1,"statistics":{"wins":3}}"#))
        XCTAssertEqual(stats.wins, 3)
        XCTAssertEqual(stats.achievements, AchievementsState())
    }
}
