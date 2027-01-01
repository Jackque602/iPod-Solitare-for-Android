import XCTest
@testable import SolitaireEngine

final class LeaderboardTests: XCTestCase {

    private func game(
        won: Bool,
        moves: Int,
        seconds: Int64,
        at timestamp: Int64 = 1_700_000_000_000
    ) -> CompletedGame {
        CompletedGame(
            timestampMillis: timestamp,
            seed: Int64(moves),
            drawMode: .drawThree,
            won: won,
            moves: moves,
            durationSeconds: seconds,
            gameScore: won ? Scoring.winNet : -52,
            bankAfter: 0
        )
    }

    /// History is newest-first, the way `gameCompleted` builds it.
    private func statistics(_ games: [CompletedGame]) -> Statistics {
        var stats = Statistics()
        for game in games.reversed() { stats = stats.gameCompleted(game) }
        return stats
    }

    func testFastestWinsAreRankedByDurationAndCappedAtFive() {
        let stats = statistics([
            game(won: true, moves: 150, seconds: 400),
            game(won: true, moves: 120, seconds: 100),
            game(won: true, moves: 130, seconds: 250),
            game(won: true, moves: 140, seconds: 900),
            game(won: true, moves: 110, seconds: 320),
            game(won: true, moves: 160, seconds: 180),
            game(won: true, moves: 170, seconds: 600),
        ])
        let fastest = stats.fastestWins()
        XCTAssertEqual(fastest.count, 5, "the board shows the top five")
        XCTAssertEqual(fastest.map(\.durationSeconds), [100, 180, 250, 320, 400])
    }

    func testFewestMoveWinsAreRankedByMoveCount() {
        let stats = statistics([
            game(won: true, moves: 150, seconds: 400),
            game(won: true, moves: 98, seconds: 1000),
            game(won: true, moves: 220, seconds: 90),
        ])
        XCTAssertEqual(stats.fewestMoveWins().map(\.moves), [98, 150, 220])
    }

    func testLostGamesNeverAppearOnEitherBoard() {
        let stats = statistics([
            game(won: false, moves: 3, seconds: 5),
            game(won: true, moves: 120, seconds: 300),
            game(won: false, moves: 1, seconds: 1),
        ])
        XCTAssertEqual(stats.fastestWins().map(\.moves), [120])
        XCTAssertEqual(stats.fewestMoveWins().map(\.moves), [120])
    }

    func testTiesKeepTheOlderRecordFirst() {
        let older = game(won: true, moves: 100, seconds: 200, at: 1_000)
        let newer = game(won: true, moves: 100, seconds: 200, at: 2_000)
        let stats = statistics([newer, older])
        XCTAssertEqual(stats.fastestWins().map(\.timestampMillis), [1_000, 2_000])
        XCTAssertEqual(stats.fewestMoveWins().map(\.timestampMillis), [1_000, 2_000])
    }

    func testEmptyAndLimitEdgeCases() {
        XCTAssertTrue(Statistics().fastestWins().isEmpty)
        XCTAssertTrue(Statistics().fewestMoveWins().isEmpty)

        let stats = statistics([game(won: true, moves: 100, seconds: 100)])
        XCTAssertEqual(stats.fastestWins(limit: 3).count, 1, "fewer wins than the limit is fine")
        XCTAssertTrue(stats.fastestWins(limit: 0).isEmpty)
    }

    func testBoardsSurviveAStatisticsRoundTrip() throws {
        let stats = statistics([
            game(won: true, moves: 111, seconds: 222),
            game(won: true, moves: 99, seconds: 333),
        ])
        let decoded = try XCTUnwrap(StatisticsCodec.decode(StatisticsCodec.encode(stats)))
        XCTAssertEqual(decoded.fastestWins().map(\.durationSeconds), [222, 333])
        XCTAssertEqual(decoded.fewestMoveWins().map(\.moves), [99, 111])
    }
}

final class AppearanceAndCardStyleTests: XCTestCase {

    func testNewSettingsDefaultToSystemAppearanceAndFullScreen() {
        let settings = AppSettingsCodec.decode("")
        XCTAssertEqual(settings.appearance, .system)
        XCTAssertFalse(settings.miniPlayer)
    }

    func testAppearanceAndMiniPlayerRoundTrip() {
        let custom = AppSettings(appearance: .dark, miniPlayer: true)
        let decoded = AppSettingsCodec.decode(AppSettingsCodec.encode(custom))
        XCTAssertEqual(decoded.appearance, .dark)
        XCTAssertTrue(decoded.miniPlayer)
    }

    func testTheTraditionalColorStyleIsAvailableAndPersists() {
        let decoded = AppSettingsCodec.decode(#"{"version":3,"suitStyle":"COLOR"}"#)
        XCTAssertEqual(decoded.suitStyle, .color)
        XCTAssertEqual(SuitStyle.allCases.count, 6, "the picker offers every style")
    }

    /// The classic green-table style has to survive the trip between the
    /// platforms, or an Android backup would reset the iOS settings.
    func testTheClassicStyleRoundTripsWithAndroid() {
        let decoded = AppSettingsCodec.decode(#"{"version":3,"suitStyle":"CLASSIC"}"#)
        XCTAssertEqual(decoded.suitStyle, .classic)
        XCTAssertEqual(AppSettingsCodec.decode(AppSettingsCodec.encode(decoded)).suitStyle, .classic)
    }

    /// Both red-in-red styles colour the red suits; the rest tell them
    /// apart by shape, which is what keeps 1-bit e-ink readable.
    func testOnlyTheColourDecksUseRedInk() {
        XCTAssertTrue(SuitStyle.color.usesRedInk)
        XCTAssertTrue(SuitStyle.classic.usesRedInk)
        for style in [SuitStyle.inverted, .outline, .letters, .filled] {
            XCTAssertFalse(style.usesRedInk, "\(style) should not use red ink")
        }
    }

    /// Settings written by an Android build that predates these fields.
    func testOlderAndroidSettingsStillDecode() {
        let text = #"{"version":3,"drawMode":"DRAW_THREE","eInkMode":true,"suitStyle":"INVERTED","timerDetail":"MINUTES","keyBindings":{"bindings":{"U":"UNDO"}}}"#
        let decoded = AppSettingsCodec.decode(text)
        XCTAssertEqual(decoded.appearance, .system)
        XCTAssertFalse(decoded.miniPlayer)
        XCTAssertEqual(decoded.suitStyle, .inverted)
    }

    func testAppearanceSurvivesABackupRoundTrip() throws {
        let backup = BackupData(
            statistics: Statistics(),
            settings: AppSettings(suitStyle: .color, appearance: .dark, miniPlayer: true)
        )
        let decoded = try XCTUnwrap(BackupCodec.decode(BackupCodec.encode(backup)))
        XCTAssertEqual(decoded.settings?.appearance, .dark)
        XCTAssertEqual(decoded.settings?.suitStyle, .color)
        XCTAssertEqual(decoded.settings?.miniPlayer, true)
    }
}
