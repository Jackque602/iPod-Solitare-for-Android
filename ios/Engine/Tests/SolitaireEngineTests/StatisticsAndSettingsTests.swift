import XCTest
@testable import SolitaireEngine

final class StatisticsTests: XCTestCase {

    private func completed(
        won: Bool,
        gameScore: Int? = nil,
        moves: Int = 100,
        seconds: Int64 = 300,
        bankAfter: Int64 = 0
    ) -> CompletedGame {
        CompletedGame(
            timestampMillis: 1_700_000_000_000,
            seed: 1,
            drawMode: .drawOne,
            won: won,
            moves: moves,
            durationSeconds: seconds,
            gameScore: gameScore ?? (won ? Scoring.winNet : -52),
            bankAfter: bankAfter
        )
    }

    func testBankTracksDeltasWithHighAndLowWaterMarks() {
        var stats = Statistics().dealStarted().applyingScoreDelta(Scoring.newDeal)
        XCTAssertEqual(stats.bank, -52)
        XCTAssertEqual(stats.lowestBank, -52)
        XCTAssertEqual(stats.highestBank, 0)
        XCTAssertEqual(stats.gamesStarted, 1)

        for _ in 0..<52 {
            stats = stats.applyingScoreDelta(Scoring.cardToFoundation, foundationCardsDelta: 1)
        }
        XCTAssertEqual(stats.bank, Int64(Scoring.winNet))
        XCTAssertEqual(stats.highestBank, 208)
        XCTAssertEqual(stats.lowestBank, -52)
        XCTAssertEqual(stats.totalFoundationCards, 52)
    }

    func testUndoingAFoundationMoveTakesTheCardCountBack() {
        var stats = Statistics().applyingScoreDelta(5, foundationCardsDelta: 1)
        stats = stats.applyingScoreDelta(-5, foundationCardsDelta: -1)
        XCTAssertEqual(stats.totalFoundationCards, 0)
        XCTAssertEqual(stats.bank, 0)
        XCTAssertEqual(stats.highestBank, 5, "watermarks remember momentary peaks")
    }

    func testBankMayGoAndStayNegative() {
        var stats = Statistics()
        for _ in 0..<3 { stats = stats.applyingScoreDelta(Scoring.newDeal) }
        XCTAssertEqual(stats.bank, -156)
        XCTAssertEqual(stats.lowestBank, -156)
    }

    func testWinsAndLossesDriveTheStreakCounters() {
        var stats = Statistics()
        stats = stats.gameCompleted(completed(won: true))
        stats = stats.gameCompleted(completed(won: true))
        XCTAssertEqual(stats.wins, 2)
        XCTAssertEqual(stats.currentWinStreak, 2)
        XCTAssertEqual(stats.bestWinStreak, 2)
        XCTAssertEqual(stats.currentLossStreak, 0)

        stats = stats.gameCompleted(completed(won: false))
        XCTAssertEqual(stats.losses, 1)
        XCTAssertEqual(stats.currentWinStreak, 0)
        XCTAssertEqual(stats.bestWinStreak, 2)
        XCTAssertEqual(stats.currentLossStreak, 1)
        XCTAssertEqual(stats.worstLossStreak, 1)

        stats = stats.gameCompleted(completed(won: true))
        XCTAssertEqual(stats.currentWinStreak, 1)
        XCTAssertEqual(stats.currentLossStreak, 0)
    }

    func testScoreExtremesAndAveragesComeFromCompletedGames() throws {
        var stats = Statistics()
        stats = stats.gameCompleted(completed(won: true, gameScore: 208))
        stats = stats.gameCompleted(completed(won: false, gameScore: -52))
        stats = stats.gameCompleted(completed(won: false, gameScore: -12))
        XCTAssertEqual(stats.bestGameScore, 208)
        XCTAssertEqual(stats.worstGameScore, -52)
        XCTAssertEqual(try XCTUnwrap(stats.averageGameScore), Double(208 - 52 - 12) / 3.0, accuracy: 1e-9)
        XCTAssertEqual(stats.totalTimeSeconds, 900)
        XCTAssertEqual(stats.totalMoves, 300)
    }

    func testEmptyStatisticsHaveNoAverage() {
        XCTAssertNil(Statistics().averageGameScore)
    }

    func testHistoryKeepsTheMostRecentGamesUpToTheLimit() {
        var stats = Statistics()
        for i in 0..<(Statistics.historyLimit + 20) {
            stats = stats.gameCompleted(completed(won: i % 2 == 0, moves: i))
        }
        XCTAssertEqual(stats.history.count, Statistics.historyLimit)
        XCTAssertEqual(stats.history.first?.moves, Statistics.historyLimit + 19, "newest game first")
    }

    func testExportImportRoundtrips() throws {
        var stats = Statistics().dealStarted().applyingScoreDelta(-52)
        stats = stats.gameCompleted(completed(won: true, bankAfter: 208))
        let decoded = try XCTUnwrap(StatisticsCodec.decode(StatisticsCodec.encode(stats)))
        XCTAssertEqual(decoded, stats)
    }

    func testCorruptImportsDecodeToNil() {
        XCTAssertNil(StatisticsCodec.decode(""))
        XCTAssertNil(StatisticsCodec.decode("{"))
        XCTAssertNil(StatisticsCodec.decode(#"{"version":1}"#))
    }
}

final class AppSettingsTests: XCTestCase {

    func testDefaultsAreInvertedRedSuitsAndDrawThree() {
        let settings = AppSettingsCodec.decode("")
        XCTAssertEqual(settings.suitStyle, .inverted)
        XCTAssertEqual(settings.timerDetail, .minutes)
        XCTAssertEqual(settings.drawMode, .drawThree)
        XCTAssertEqual(settings.version, AppSettings.currentVersion)
        XCTAssertFalse(settings.eInkMode, "iOS screens are not e-ink, so the mode starts off")
    }

    func testSettingsRoundtripThroughJson() {
        let custom = AppSettings(
            drawMode: .drawThree,
            eInkMode: true,
            suitStyle: .letters,
            timerDetail: .seconds,
            keyBindings: KeyBindings.defaults().rebinding(.hint, to: "Q")
        )
        let decoded = AppSettingsCodec.decode(AppSettingsCodec.encode(custom))
        var expected = custom
        expected.version = AppSettings.currentVersion
        XCTAssertEqual(decoded, expected)
    }

    func testV1FilesOnTheOldOutlineDefaultMigrateToInverted() {
        let decoded = AppSettingsCodec.decode(#"{"suitStyle":"OUTLINE","eInkMode":true}"#)
        XCTAssertEqual(decoded.suitStyle, .inverted)
        XCTAssertEqual(decoded.version, AppSettings.currentVersion)
    }

    func testV2FilesKeepADeliberatelyChosenOutline() {
        XCTAssertEqual(
            AppSettingsCodec.decode(#"{"version":2,"suitStyle":"OUTLINE"}"#).suitStyle,
            .outline
        )
    }

    func testV2FilesOnTheOldDrawOneDefaultMigrateToDrawThree() {
        XCTAssertEqual(
            AppSettingsCodec.decode(#"{"version":2,"drawMode":"DRAW_ONE"}"#).drawMode,
            .drawThree
        )
    }

    func testV3FilesKeepADeliberatelyChosenDrawOne() {
        XCTAssertEqual(
            AppSettingsCodec.decode(#"{"version":3,"drawMode":"DRAW_ONE"}"#).drawMode,
            .drawOne
        )
    }

    func testCorruptSettingsFallBackToDefaults() {
        XCTAssertEqual(AppSettingsCodec.decode("{").suitStyle, .inverted)
        XCTAssertEqual(AppSettingsCodec.decode(#"{"suitStyle":"MAUVE"}"#).suitStyle, .inverted)
    }
}

final class KeyBindingsTests: XCTestCase {

    func testDefaultsCoverEveryAction() {
        let defaults = KeyBindings.defaults()
        for action in KeyAction.allCases {
            XCTAssertFalse(defaults.keys(for: action).isEmpty, "no default key for \(action)")
        }
    }

    func testLookupsAreCaseInsensitive() {
        let defaults = KeyBindings.defaults()
        XCTAssertEqual(defaults.action(for: "space"), .draw)
        XCTAssertEqual(defaults.action(for: "SPACE"), .draw)
        XCTAssertNil(defaults.action(for: "F12"))
    }

    func testRebindingStealsTheKeyFromItsPreviousAction() {
        let bindings = KeyBindings.defaults().rebinding(.hint, to: "SPACE")
        XCTAssertEqual(bindings.action(for: "SPACE"), .hint)
        XCTAssertFalse(bindings.keys(for: .draw).contains("SPACE"))
        XCTAssertFalse(bindings.keys(for: .draw).isEmpty, "DRAW keeps its other default key")
    }

    func testClearRemovesAllKeysOfAnAction() {
        XCTAssertTrue(KeyBindings.defaults().clearing(.undo).keys(for: .undo).isEmpty)
    }
}
