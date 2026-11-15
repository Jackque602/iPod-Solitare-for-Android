import Foundation

/// One finished (won or abandoned) deal, kept in the history list.
public struct CompletedGame: Codable, Equatable, Sendable {
    public let timestampMillis: Int64
    public let seed: Int64
    public let drawMode: DrawMode
    public let won: Bool
    public let moves: Int
    public let durationSeconds: Int64
    /// This deal's own net score: -52 buy-in + $5 per foundation card.
    public let gameScore: Int
    /// Cumulative bank right after this game ended.
    public let bankAfter: Int64

    public init(
        timestampMillis: Int64,
        seed: Int64,
        drawMode: DrawMode,
        won: Bool,
        moves: Int,
        durationSeconds: Int64,
        gameScore: Int,
        bankAfter: Int64
    ) {
        self.timestampMillis = timestampMillis
        self.seed = seed
        self.drawMode = drawMode
        self.won = won
        self.moves = moves
        self.durationSeconds = durationSeconds
        self.gameScore = gameScore
        self.bankAfter = bankAfter
    }
}

/// All persistent player statistics, including the cumulative money score
/// ("bank") and achievement progress. Immutable: every event produces an
/// updated copy, which keeps the arithmetic trivially testable.
///
/// Decoding tolerates missing keys because the Android app omits fields
/// that still hold their default value.
public struct Statistics: Codable, Equatable, Sendable {
    public var gamesStarted: Int
    public var wins: Int
    public var losses: Int
    public var currentWinStreak: Int
    public var bestWinStreak: Int
    public var currentLossStreak: Int
    public var worstLossStreak: Int
    public var totalMoves: Int64
    public var totalTimeSeconds: Int64
    /// Net number of cards ever moved onto foundations (undo subtracts).
    public var totalFoundationCards: Int64
    /// The cumulative iPod money score. May be negative.
    public var bank: Int64
    public var highestBank: Int64
    public var lowestBank: Int64
    public var bestGameScore: Int?
    public var worstGameScore: Int?
    public var sumGameScores: Int64
    public var history: [CompletedGame]
    public var achievements: AchievementsState

    public static let historyLimit = 100

    public init(
        gamesStarted: Int = 0,
        wins: Int = 0,
        losses: Int = 0,
        currentWinStreak: Int = 0,
        bestWinStreak: Int = 0,
        currentLossStreak: Int = 0,
        worstLossStreak: Int = 0,
        totalMoves: Int64 = 0,
        totalTimeSeconds: Int64 = 0,
        totalFoundationCards: Int64 = 0,
        bank: Int64 = 0,
        highestBank: Int64 = 0,
        lowestBank: Int64 = 0,
        bestGameScore: Int? = nil,
        worstGameScore: Int? = nil,
        sumGameScores: Int64 = 0,
        history: [CompletedGame] = [],
        achievements: AchievementsState = AchievementsState()
    ) {
        self.gamesStarted = gamesStarted
        self.wins = wins
        self.losses = losses
        self.currentWinStreak = currentWinStreak
        self.bestWinStreak = bestWinStreak
        self.currentLossStreak = currentLossStreak
        self.worstLossStreak = worstLossStreak
        self.totalMoves = totalMoves
        self.totalTimeSeconds = totalTimeSeconds
        self.totalFoundationCards = totalFoundationCards
        self.bank = bank
        self.highestBank = highestBank
        self.lowestBank = lowestBank
        self.bestGameScore = bestGameScore
        self.worstGameScore = worstGameScore
        self.sumGameScores = sumGameScores
        self.history = history
        self.achievements = achievements
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func int(_ key: CodingKeys) throws -> Int { try c.decodeIfPresent(Int.self, forKey: key) ?? 0 }
        func long(_ key: CodingKeys) throws -> Int64 { try c.decodeIfPresent(Int64.self, forKey: key) ?? 0 }
        self.init(
            gamesStarted: try int(.gamesStarted),
            wins: try int(.wins),
            losses: try int(.losses),
            currentWinStreak: try int(.currentWinStreak),
            bestWinStreak: try int(.bestWinStreak),
            currentLossStreak: try int(.currentLossStreak),
            worstLossStreak: try int(.worstLossStreak),
            totalMoves: try long(.totalMoves),
            totalTimeSeconds: try long(.totalTimeSeconds),
            totalFoundationCards: try long(.totalFoundationCards),
            bank: try long(.bank),
            highestBank: try long(.highestBank),
            lowestBank: try long(.lowestBank),
            bestGameScore: try c.decodeIfPresent(Int.self, forKey: .bestGameScore),
            worstGameScore: try c.decodeIfPresent(Int.self, forKey: .worstGameScore),
            sumGameScores: try long(.sumGameScores),
            history: try c.decodeIfPresent([CompletedGame].self, forKey: .history) ?? [],
            achievements: try c.decodeIfPresent(AchievementsState.self, forKey: .achievements)
                ?? AchievementsState()
        )
    }

    public var gamesCompleted: Int { wins + losses }

    public var averageGameScore: Double? {
        gamesCompleted == 0 ? nil : Double(sumGameScores) / Double(gamesCompleted)
    }

    /// The quickest wins on record, fastest first.
    ///
    /// Both leaderboards read `history`, which keeps the most recent
    /// `historyLimit` completed games, so they cover recent play rather
    /// than all time. Ties break towards the older game, so a record has
    /// to be beaten outright to be displaced.
    public func fastestWins(limit: Int = 5) -> [CompletedGame] {
        rankedWins(limit: limit) { lhs, rhs in
            lhs.durationSeconds != rhs.durationSeconds
                ? lhs.durationSeconds < rhs.durationSeconds
                : lhs.timestampMillis < rhs.timestampMillis
        }
    }

    /// The wins played in the fewest moves, fewest first.
    public func fewestMoveWins(limit: Int = 5) -> [CompletedGame] {
        rankedWins(limit: limit) { lhs, rhs in
            lhs.moves != rhs.moves
                ? lhs.moves < rhs.moves
                : lhs.timestampMillis < rhs.timestampMillis
        }
    }

    private func rankedWins(
        limit: Int,
        by areInIncreasingOrder: (CompletedGame, CompletedGame) -> Bool
    ) -> [CompletedGame] {
        guard limit > 0 else { return [] }
        return Array(history.filter(\.won).sorted(by: areInIncreasingOrder).prefix(limit))
    }

    /// Apply a money delta (deal buy-in, foundation move or undo) to the
    /// bank. `foundationCardsDelta` is +1 when a card landed on a
    /// foundation, -1 when one left (including via undo), 0 otherwise.
    public func applyingScoreDelta(_ delta: Int, foundationCardsDelta: Int = 0) -> Statistics {
        if delta == 0 && foundationCardsDelta == 0 { return self }
        var copy = self
        copy.bank = bank + Int64(delta)
        copy.highestBank = max(highestBank, copy.bank)
        copy.lowestBank = min(lowestBank, copy.bank)
        copy.totalFoundationCards = totalFoundationCards + Int64(foundationCardsDelta)
        return copy
    }

    /// Called when a new deal starts. The -52 buy-in goes through
    /// `applyingScoreDelta`.
    public func dealStarted() -> Statistics {
        var copy = self
        copy.gamesStarted = gamesStarted + 1
        return copy
    }

    /// Called when a deal ends - won, or abandoned after at least one move
    /// (starting a new game or restarting mid-deal counts as a loss).
    public func gameCompleted(_ game: CompletedGame) -> Statistics {
        var copy = self
        copy.wins = game.won ? wins + 1 : wins
        copy.losses = game.won ? losses : losses + 1
        let winStreak = game.won ? currentWinStreak + 1 : 0
        let lossStreak = game.won ? 0 : currentLossStreak + 1
        copy.currentWinStreak = winStreak
        copy.bestWinStreak = max(bestWinStreak, winStreak)
        copy.currentLossStreak = lossStreak
        copy.worstLossStreak = max(worstLossStreak, lossStreak)
        copy.totalMoves = totalMoves + Int64(game.moves)
        copy.totalTimeSeconds = totalTimeSeconds + game.durationSeconds
        copy.bestGameScore = max(bestGameScore ?? game.gameScore, game.gameScore)
        copy.worstGameScore = min(worstGameScore ?? game.gameScore, game.gameScore)
        copy.sumGameScores = sumGameScores + Int64(game.gameScore)
        copy.history = Array(([game] + history).prefix(Statistics.historyLimit))
        return copy
    }
}

/// Versioned envelope used for the legacy statistics-only export.
public struct StatisticsExport: Codable, Sendable {
    public var version: Int
    public var statistics: Statistics

    public init(version: Int = 1, statistics: Statistics) {
        self.version = version
        self.statistics = statistics
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        statistics = try c.decode(Statistics.self, forKey: .statistics)
    }
}

public enum StatisticsCodec {

    public static func encode(_ statistics: Statistics) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        guard let data = try? encoder.encode(StatisticsExport(statistics: statistics)),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// Returns nil instead of throwing on malformed/corrupt input.
    public static func decode(_ text: String) -> Statistics? {
        guard let data = text.data(using: .utf8) else { return nil }
        return (try? JSONDecoder().decode(StatisticsExport.self, from: data))?.statistics
    }
}
