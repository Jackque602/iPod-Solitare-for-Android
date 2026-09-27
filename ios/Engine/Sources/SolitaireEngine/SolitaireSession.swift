import Foundation

/// The complete game session: current deal + cumulative bank + statistics
/// + achievement tracking, with every scoring and bookkeeping rule in one
/// tested place. The UI layer only forwards intents and persists
/// `toSavedGame()` / `stats` after each call.
///
/// Clock-free by design: callers pass wall-clock timestamps in and tick
/// the elapsed-seconds counter, so every rule stays deterministic under
/// test.
public final class SolitaireSession {

    public private(set) var game: KlondikeGame
    public private(set) var stats: Statistics
    public private(set) var elapsedSeconds: Int64

    /// True once this deal's win or loss has been recorded in `stats`.
    private var dealSettled: Bool

    private var hintCycle: [Move] = []
    private var hintIndex: Int = -1
    private var hintStateMoveCount: Int = -1

    /// King arrangements seen at any point along the current deal.
    private var kingPatternsSeen: Set<AchievementId>
    private var newlyUnlocked: [AchievementId] = []

    private init(game: KlondikeGame, stats: Statistics, elapsedSeconds: Int64, dealSettled: Bool) {
        self.game = game
        self.stats = stats
        self.elapsedSeconds = elapsedSeconds
        self.dealSettled = dealSettled
        self.kingPatternsSeen = Achievements.kingPatterns(at: game.state)
    }

    public var state: GameState { game.state }
    public var bank: Int64 { stats.bank }
    public var canUndo: Bool { game.canUndo }
    public var isWon: Bool { state.isWon }

    /// Start a fresh deal, charging the $52 buy-in. If the current deal
    /// has at least one move played and is unfinished, it is recorded as a
    /// loss first. Restarting the same seed is just a new deal with the
    /// old seed: it charges another $52, exactly like the original iPod
    /// game.
    public func newDeal(seed: Int64, drawMode: DrawMode, timestampMillis: Int64) {
        settleAsLossIfNeeded(timestampMillis)
        game = KlondikeGame.newDeal(seed: seed, drawMode: drawMode)
        elapsedSeconds = 0
        dealSettled = false
        resetHints()
        kingPatternsSeen = Achievements.kingPatterns(at: state)
        stats = stats.dealStarted().applyingScoreDelta(Scoring.newDeal)
    }

    public func restartDeal(timestampMillis: Int64) {
        newDeal(seed: state.seed, drawMode: state.drawMode, timestampMillis: timestampMillis)
    }

    /// Play a move. Score deltas go straight into the bank; winning
    /// settles the deal into the statistics. Returns nil when illegal.
    @discardableResult
    public func tryMove(_ move: Move, timestampMillis: Int64) -> MoveResult? {
        guard !isWon, let result = game.tryMove(move) else { return nil }
        resetHints()
        kingPatternsSeen.formUnion(Achievements.kingPatterns(at: result.state))
        stats = stats.applyingScoreDelta(
            result.scoreDelta,
            foundationCardsDelta: foundationDelta(result.scoreDelta)
        )
        if result.won { settleAsWin(timestampMillis) }
        return result
    }

    /// Undo the last move, refunding its score change exactly.
    @discardableResult
    public func undo() -> Bool {
        if isWon && dealSettled { return false }
        guard let refund = game.undo() else { return false }
        resetHints()
        // Achievements are a pure function of the surviving move log, so an
        // undone arrangement stops counting (matches save/restore).
        kingPatternsSeen = Achievements.kingPatternsSeen(
            seed: state.seed, drawMode: state.drawMode, moves: game.moves
        )
        stats = stats.applyingScoreDelta(refund, foundationCardsDelta: foundationDelta(refund))
        return true
    }

    /// Cycle through the productive moves for the current position.
    public func nextHint() -> Move? {
        if hintStateMoveCount != state.moveCount {
            hintCycle = game.hints()
            hintIndex = -1
            hintStateMoveCount = state.moveCount
        }
        guard !hintCycle.isEmpty else { return nil }
        hintIndex = (hintIndex + 1) % hintCycle.count
        return hintCycle[hintIndex]
    }

    public var isAutoCompleteAvailable: Bool { game.isAutoCompleteAvailable }

    /// Play the entire auto-complete sequence. Every card scores its
    /// normal +$5, so a finished game always nets +$208 for the deal.
    /// Returns the number of moves played.
    @discardableResult
    public func autoCompleteAll(timestampMillis: Int64) -> Int {
        var played = 0
        while !isWon, let move = game.nextAutoCompleteMove() {
            guard tryMove(move, timestampMillis: timestampMillis) != nil else { break }
            played += 1
        }
        return played
    }

    public func tick() {
        if !isWon { elapsedSeconds += 1 }
    }

    public func toSavedGame() -> SavedGame {
        game.toSavedGame(elapsedSeconds: elapsedSeconds)
    }

    /// Achievements earned since the last call; the UI announces them.
    public func consumeNewlyUnlocked() -> [AchievementId] {
        let out = newlyUnlocked
        newlyUnlocked.removeAll()
        return out
    }

    /// Replace the statistics wholesale (used by import). The bank comes
    /// with them.
    public func importStatistics(_ imported: Statistics) {
        stats = imported
    }

    private func settleAsWin(_ timestampMillis: Int64) {
        guard !dealSettled else { return }
        dealSettled = true

        var achievements = stats.achievements
        func unlock(_ id: AchievementId) {
            guard !achievements.isUnlocked(id) else { return }
            achievements.unlock(id, at: timestampMillis)
            newlyUnlocked.append(id)
        }
        if let code = Achievements.foundationConfiguration(state) {
            achievements.aceConfigurationsSeen.insert(code)
        }
        if achievements.aceConfigurationsSeen.count >= AchievementsState.aceConfigurationTotal {
            unlock(.aceGrandTour)
        }
        if !Achievements.usedRecycle(game.moves) { unlock(.singlePass) }
        // Stable announcement order regardless of Set iteration order.
        for id in AchievementId.allCases where kingPatternsSeen.contains(id) { unlock(id) }

        stats = stats.gameCompleted(
            CompletedGame(
                timestampMillis: timestampMillis,
                seed: state.seed,
                drawMode: state.drawMode,
                won: true,
                moves: state.moveCount,
                durationSeconds: elapsedSeconds,
                gameScore: Scoring.gameScore(state),
                bankAfter: stats.bank
            )
        )
        stats.achievements = achievements
    }

    private func settleAsLossIfNeeded(_ timestampMillis: Int64) {
        guard !dealSettled, state.moveCount > 0 else { return }
        dealSettled = true
        stats = stats.gameCompleted(
            CompletedGame(
                timestampMillis: timestampMillis,
                seed: state.seed,
                drawMode: state.drawMode,
                won: false,
                moves: state.moveCount,
                durationSeconds: elapsedSeconds,
                gameScore: Scoring.gameScore(state),
                bankAfter: stats.bank
            )
        )
    }

    private func foundationDelta(_ scoreDelta: Int) -> Int {
        switch scoreDelta {
        case Scoring.cardToFoundation: return 1
        case Scoring.cardOffFoundation: return -1
        default: return 0
        }
    }

    private func resetHints() {
        hintStateMoveCount = -1
    }

    /// Create a session at app start. When `savedGame` restores an
    /// in-progress deal, NO buy-in is charged - the $52 was paid when that
    /// deal originally started. Only a missing/corrupt save (or one that
    /// finished) starts a fresh deal, which does pay $52.
    public static func start(
        stats: Statistics,
        savedGame: SavedGame?,
        newSeed: Int64,
        drawMode: DrawMode,
        timestampMillis: Int64
    ) -> SolitaireSession {
        if let savedGame, let restored = KlondikeGame.restore(savedGame), !restored.state.isWon {
            let session = SolitaireSession(
                game: restored,
                stats: stats,
                elapsedSeconds: savedGame.elapsedSeconds,
                dealSettled: false
            )
            // Recover arrangements seen earlier in the restored deal.
            session.kingPatternsSeen = Achievements.kingPatternsSeen(
                seed: savedGame.seed, drawMode: savedGame.drawMode, moves: savedGame.moves
            )
            return session
        }
        let session = SolitaireSession(
            game: KlondikeGame.newDeal(seed: newSeed, drawMode: drawMode),
            stats: stats,
            elapsedSeconds: 0,
            dealSettled: false
        )
        session.stats = session.stats.dealStarted().applyingScoreDelta(Scoring.newDeal)
        return session
    }

    // MARK: - Test seams

    /// Jump to a crafted position without touching the bank.
    func forceStateForTest(_ target: GameState) {
        game = KlondikeGame.atState(target)
        resetHints()
        kingPatternsSeen = Achievements.kingPatterns(at: target)
    }

    var kingPatternsSeenForTest: Set<AchievementId> { kingPatternsSeen }
}
