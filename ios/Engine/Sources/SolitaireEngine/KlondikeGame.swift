import Foundation

/// A mutable game session on top of the pure `Klondike` rules.
///
/// Keeps a full snapshot history so undo is exact (state, move count AND
/// score are restored precisely), plus the move log so the whole session
/// can be persisted as (seed + moves) and replayed deterministically.
public final class KlondikeGame {

    private struct HistoryEntry {
        let stateBefore: GameState
        let scoreDelta: Int
    }

    public private(set) var state: GameState
    private var history: [HistoryEntry] = []
    private var moveLog: [Move] = []

    private init(state: GameState) {
        self.state = state
    }

    /// All moves played so far, in order.
    public var moves: [Move] { moveLog }

    public var canUndo: Bool { !history.isEmpty }

    /// Try to play `move`. Returns the result (including the money delta
    /// the caller must add to the cumulative bank) or nil when illegal.
    @discardableResult
    public func tryMove(_ move: Move) -> MoveResult? {
        guard let result = Klondike.apply(state, move) else { return nil }
        history.append(HistoryEntry(stateBefore: state, scoreDelta: result.scoreDelta))
        moveLog.append(move)
        state = result.state
        return result
    }

    /// Undo the last move. Returns the money delta to apply to the bank
    /// (the exact negation of what the move earned) or nil if there is
    /// nothing to undo.
    public func undo() -> Int? {
        guard let entry = history.popLast() else { return nil }
        moveLog.removeLast()
        state = entry.stateBefore
        return -entry.scoreDelta
    }

    public func hints() -> [Move] { Klondike.hints(state) }

    public var isAutoCompleteAvailable: Bool { Klondike.isAutoCompleteAvailable(state) }

    public func nextAutoCompleteMove() -> Move? { Klondike.nextAutoCompleteMove(state) }

    public func toSavedGame(elapsedSeconds: Int64) -> SavedGame {
        SavedGame(
            seed: state.seed,
            drawMode: state.drawMode,
            moves: moveLog,
            elapsedSeconds: elapsedSeconds
        )
    }

    /// Start a fresh deal. The caller applies `Scoring.newDeal` to the bank.
    public static func newDeal(seed: Int64, drawMode: DrawMode) -> KlondikeGame {
        KlondikeGame(state: Dealer.deal(seed: seed, drawMode: drawMode))
    }

    /// Test seam: a game standing at an arbitrary crafted position.
    static func atState(_ state: GameState) -> KlondikeGame {
        KlondikeGame(state: state)
    }

    /// Rebuild a session from a save by replaying its move log from the
    /// seed. Restoring never charges the $52 buy-in again - that happened
    /// when the deal originally started. Returns nil when the save is
    /// corrupt (a logged move no longer applies).
    public static func restore(_ saved: SavedGame) -> KlondikeGame? {
        let game = newDeal(seed: saved.seed, drawMode: saved.drawMode)
        for move in saved.moves {
            if game.tryMove(move) == nil { return nil }
        }
        return game
    }
}
