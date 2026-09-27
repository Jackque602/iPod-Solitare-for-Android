import XCTest
@testable import SolitaireEngine

/// Proves the iOS engine reads what the Android app writes, and vice
/// versa. Every literal below is real output captured from the Kotlin
/// engine (`SavedGameCodec`, `StatisticsCodec`, `AppSettingsCodec`,
/// `BackupCodec`), only whitespace-compacted.
///
/// Android quirk this pins down: saved games tag a move's type with the
/// key `"t"`, while backup exports use `"type"` - two differently
/// configured kotlinx-serialization instances. Both must decode here.
final class AndroidInteropTests: XCTestCase {

    // A game in progress: seed 1, Draw 3, 40 moves played, 7 seconds in.
    private let androidSavedGame = #"""
    {"seed":1,"drawMode":"DRAW_THREE","moves":[{"t":"tf","column":1,"foundation":1},{"t":"tf","column":5,"foundation":0},{"t":"ft","foundation":1,"column":6},{"t":"draw"},{"t":"tf","column":6,"foundation":2},{"t":"tt","fromColumn":1,"cardIndex":0,"toColumn":0},{"t":"ft","foundation":2,"column":6},{"t":"tf","column":6,"foundation":3},{"t":"draw"},{"t":"draw"},{"t":"ft","foundation":3,"column":6},{"t":"tf","column":6,"foundation":1},{"t":"draw"},{"t":"ft","foundation":1,"column":6},{"t":"tf","column":6,"foundation":1},{"t":"ft","foundation":1,"column":6},{"t":"draw"},{"t":"tf","column":6,"foundation":3},{"t":"tf","column":6,"foundation":0},{"t":"draw"},{"t":"draw"},{"t":"wt","column":1},{"t":"draw"},{"t":"wt","column":2},{"t":"tt","fromColumn":5,"cardIndex":4,"toColumn":2},{"t":"recycle"},{"t":"draw"},{"t":"draw"},{"t":"draw"},{"t":"draw"},{"t":"draw"},{"t":"wt","column":5},{"t":"draw"},{"t":"wt","column":5},{"t":"tt","fromColumn":5,"cardIndex":4,"toColumn":1},{"t":"tt","fromColumn":2,"cardIndex":3,"toColumn":1},{"t":"draw"},{"t":"tt","fromColumn":1,"cardIndex":1,"toColumn":5},{"t":"tt","fromColumn":5,"cardIndex":4,"toColumn":1},{"t":"tt","fromColumn":1,"cardIndex":3,"toColumn":2}],"elapsedSeconds":7}
    """#

    // The same session exported as gameplay data (note: "type" tags).
    private let androidBackup = #"""
    {"version":2,"statistics":{"gamesStarted":1,"wins":0,"losses":0,"currentWinStreak":0,"bestWinStreak":0,"currentLossStreak":0,"worstLossStreak":0,"totalMoves":0,"totalTimeSeconds":0,"totalFoundationCards":3,"bank":-37,"highestBank":0,"lowestBank":-52,"bestGameScore":null,"worstGameScore":null,"sumGameScores":0,"history":[],"achievements":{"unlocked":{},"aceConfigurationsSeen":[]}},"settings":{"version":1,"drawMode":"DRAW_THREE","eInkMode":true,"suitStyle":"INVERTED","timerDetail":"MINUTES","keyBindings":{"bindings":{"DPAD_LEFT":"LEFT","DPAD_RIGHT":"RIGHT","DPAD_UP":"UP","DPAD_DOWN":"DOWN","J":"LEFT","L":"RIGHT","I":"UP","K":"DOWN","DPAD_CENTER":"CONFIRM","ENTER":"CONFIRM","X":"CANCEL","SPACE":"DRAW","D":"DRAW","F":"TO_FOUNDATION","U":"UNDO","Z":"UNDO","H":"HINT","A":"AUTO_COMPLETE","N":"NEW_GAME","R":"RESTART_DEAL","M":"MENU","S":"STATS","E":"FULL_REFRESH"}}},"savedGame":{"seed":1,"drawMode":"DRAW_THREE","moves":[{"type":"tf","column":1,"foundation":1},{"type":"tf","column":5,"foundation":0},{"type":"ft","foundation":1,"column":6},{"type":"draw"},{"type":"tf","column":6,"foundation":2},{"type":"tt","fromColumn":1,"cardIndex":0,"toColumn":0},{"type":"ft","foundation":2,"column":6},{"type":"tf","column":6,"foundation":3},{"type":"draw"},{"type":"draw"},{"type":"ft","foundation":3,"column":6},{"type":"tf","column":6,"foundation":1},{"type":"draw"},{"type":"ft","foundation":1,"column":6},{"type":"tf","column":6,"foundation":1},{"type":"ft","foundation":1,"column":6},{"type":"draw"},{"type":"tf","column":6,"foundation":3},{"type":"tf","column":6,"foundation":0},{"type":"draw"},{"type":"draw"},{"type":"wt","column":1},{"type":"draw"},{"type":"wt","column":2},{"type":"tt","fromColumn":5,"cardIndex":4,"toColumn":2},{"type":"recycle"},{"type":"draw"},{"type":"draw"},{"type":"draw"},{"type":"draw"},{"type":"draw"},{"type":"wt","column":5},{"type":"draw"},{"type":"wt","column":5},{"type":"tt","fromColumn":5,"cardIndex":4,"toColumn":1},{"type":"tt","fromColumn":2,"cardIndex":3,"toColumn":1},{"type":"draw"},{"type":"tt","fromColumn":1,"cardIndex":1,"toColumn":5},{"type":"tt","fromColumn":5,"cardIndex":4,"toColumn":1},{"type":"tt","fromColumn":1,"cardIndex":3,"toColumn":2}],"elapsedSeconds":7}}
    """#

    // Legacy statistics-only export. Android omits fields still holding
    // their default value, so most keys are simply absent.
    private let androidLegacyStatistics = #"""
    {"statistics":{"gamesStarted":1,"totalFoundationCards":3,"bank":-37,"lowestBank":-52}}
    """#

    private let androidSettings = #"""
    {"version":3,"drawMode":"DRAW_THREE","eInkMode":true,"suitStyle":"INVERTED","timerDetail":"MINUTES","keyBindings":{"bindings":{"DPAD_LEFT":"LEFT","DPAD_RIGHT":"RIGHT","DPAD_UP":"UP","DPAD_DOWN":"DOWN","J":"LEFT","L":"RIGHT","I":"UP","K":"DOWN","DPAD_CENTER":"CONFIRM","ENTER":"CONFIRM","X":"CANCEL","SPACE":"DRAW","D":"DRAW","F":"TO_FOUNDATION","U":"UNDO","Z":"UNDO","H":"HINT","A":"AUTO_COMPLETE","N":"NEW_GAME","R":"RESTART_DEAL","M":"MENU","S":"STATS","E":"FULL_REFRESH"}}}
    """#

    /// The position the Kotlin engine reports after replaying those moves.
    private func assertMatchesAndroidPosition(_ state: GameState, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(state.moveCount, 40, file: file, line: line)
        XCTAssertEqual(state.stock.codes, "4c", file: file, line: line)
        XCTAssertEqual(
            state.waste.codes,
            "8H TH 6H 4S KS 7H 5D AH 3H JC KC 7D 6D 9C AS 2S 2D 3D 7C",
            file: file, line: line
        )
        XCTAssertEqual(state.tableauCodes(), [
            "TD 9S",
            "KD QC JD",
            "3c 8d JH TC 9H",
            "5s 5c Ts 4D",
            "3s 5h 6c 4h QD",
            "9d 2h 8s KH",
            "7s Qs 8c 6s Js QH",
        ], file: file, line: line)
        XCTAssertEqual(
            state.foundations.map(\.codes), ["AC 2C", "", "", "AD"],
            file: file, line: line
        )
        XCTAssertEqual(state.foundationCardCount, 3, file: file, line: line)
    }

    func testAndroidSavedGameReplaysToTheIdenticalPosition() throws {
        let saved = try XCTUnwrap(SavedGameCodec.decode(androidSavedGame))
        XCTAssertEqual(saved.seed, 1)
        XCTAssertEqual(saved.drawMode, .drawThree)
        XCTAssertEqual(saved.moves.count, 40)
        XCTAssertEqual(saved.elapsedSeconds, 7)

        let game = try XCTUnwrap(KlondikeGame.restore(saved))
        assertMatchesAndroidPosition(game.state)
        XCTAssertTrue(game.canUndo, "a restored Android game keeps its undo history")
    }

    func testAndroidBackupRestoresPositionScoreAndSettings() throws {
        let backup = try XCTUnwrap(BackupCodec.decode(androidBackup))
        XCTAssertEqual(backup.version, 2)
        XCTAssertEqual(backup.statistics.bank, -37)
        XCTAssertEqual(backup.statistics.totalFoundationCards, 3)
        XCTAssertEqual(backup.statistics.gamesStarted, 1)

        let settings = try XCTUnwrap(backup.settings)
        XCTAssertEqual(settings.drawMode, .drawThree)
        XCTAssertEqual(settings.suitStyle, .inverted)
        XCTAssertEqual(settings.version, AppSettings.currentVersion, "stored settings are migrated on import")
        XCTAssertEqual(settings.keyBindings.action(for: "SPACE"), .draw)

        let saved = try XCTUnwrap(backup.savedGame)
        let game = try XCTUnwrap(KlondikeGame.restore(saved))
        assertMatchesAndroidPosition(game.state)
    }

    func testImportingAnAndroidBackupDoesNotChargeAnotherBuyIn() throws {
        let backup = try XCTUnwrap(BackupCodec.decode(androidBackup))
        let session = SolitaireSession.start(
            stats: backup.statistics,
            savedGame: backup.savedGame,
            newSeed: 999,
            drawMode: .drawOne,
            timestampMillis: 1_700_000_000_000
        )
        XCTAssertEqual(session.bank, -37, "restoring a deal must not deduct another $52")
        XCTAssertEqual(session.stats.gamesStarted, 1)
        XCTAssertEqual(session.elapsedSeconds, 7)
        assertMatchesAndroidPosition(session.state)
        XCTAssertTrue(session.canUndo)
    }

    func testLegacyStatisticsOnlyExportStillImports() throws {
        let viaStatistics = try XCTUnwrap(StatisticsCodec.decode(androidLegacyStatistics))
        XCTAssertEqual(viaStatistics.bank, -37)
        XCTAssertEqual(viaStatistics.lowestBank, -52)
        XCTAssertEqual(viaStatistics.wins, 0, "absent keys fall back to their defaults")

        let viaBackup = try XCTUnwrap(BackupCodec.decode(androidLegacyStatistics))
        XCTAssertEqual(viaBackup.statistics.bank, -37)
        XCTAssertNil(viaBackup.settings)
        XCTAssertNil(viaBackup.savedGame)
    }

    func testAndroidSettingsDecodeWithEveryBinding() {
        let settings = AppSettingsCodec.decode(androidSettings)
        XCTAssertEqual(settings.timerDetail, .minutes)
        XCTAssertTrue(settings.eInkMode)
        XCTAssertEqual(settings.keyBindings.bindings.count, 23)
        XCTAssertEqual(settings.keyBindings.keys(for: .undo), ["U", "Z"])
    }

    // MARK: what iOS writes must be readable by Android

    func testSavedGamesAreWrittenWithTheShortTypeTag() throws {
        let saved = try XCTUnwrap(SavedGameCodec.decode(androidSavedGame))
        let encoded = SavedGameCodec.encode(saved)
        XCTAssertTrue(encoded.contains(#""t":"tf""#), "Android saved games tag moves with \"t\"")
        XCTAssertFalse(encoded.contains(#""type":"#))
        XCTAssertEqual(SavedGameCodec.decode(encoded), saved, "and round-trips through our own decoder")
    }

    func testBackupsAreWrittenWithTheLongTypeTag() throws {
        let backup = try XCTUnwrap(BackupCodec.decode(androidBackup))
        let encoded = BackupCodec.encode(backup)
        XCTAssertTrue(encoded.contains(#""type" : "tf""#) || encoded.contains(#""type":"tf""#),
                      "Android backups tag moves with \"type\"")

        let reDecoded = try XCTUnwrap(BackupCodec.decode(encoded))
        XCTAssertEqual(reDecoded.statistics, backup.statistics)
        XCTAssertEqual(reDecoded.savedGame, backup.savedGame)
        XCTAssertEqual(reDecoded.settings, backup.settings)
    }

    func testAchievementProgressSurvivesABackupRoundTrip() throws {
        var stats = Statistics(bank: 416, wins: 2)
        stats.achievements.unlock(.singlePass, at: 1_700_000_000_000)
        stats.achievements.aceConfigurationsSeen = ["SHDC", "HSDC"]

        let text = BackupCodec.encode(BackupData(statistics: stats, settings: AppSettings()))
        // The shape Android expects: an object keyed by achievement name.
        XCTAssertTrue(text.contains("SINGLE_PASS"))
        let decoded = try XCTUnwrap(BackupCodec.decode(text))
        XCTAssertEqual(decoded.statistics.achievements.unlockedAt(.singlePass), 1_700_000_000_000)
        XCTAssertEqual(decoded.statistics.achievements.aceConfigurationsSeen, ["SHDC", "HSDC"])
        XCTAssertFalse(decoded.statistics.achievements.isUnlocked(.kingsWest))
    }

    func testCorruptBackupsDecodeToNil() {
        XCTAssertNil(BackupCodec.decode(""))
        XCTAssertNil(BackupCodec.decode("not json"))
        XCTAssertNil(BackupCodec.decode(#"{"version":2}"#), "statistics are required")
        XCTAssertNil(BackupCodec.decode(#"{"statistics":{},"savedGame":{"seed":"x"}}"#))
    }
}
