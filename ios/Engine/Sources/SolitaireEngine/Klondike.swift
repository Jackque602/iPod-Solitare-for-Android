import Foundation

/// Pure rule engine for Klondike Solitaire. Every function is
/// side-effect free: it takes a `GameState` and returns a new one (or nil
/// when a move is illegal), which keeps all the rules testable without
/// any UI. A direct port of the Android engine's `Klondike`.
public enum Klondike {

    public static func canPlaceOnFoundation(_ card: Card, _ foundation: [Card]) -> Bool {
        guard let top = foundation.last else { return card.rank == .ace }
        return top.suit == card.suit && card.rank.value == top.rank.value + 1
    }

    public static func canPlaceOnTableau(_ card: Card, _ column: [Card]) -> Bool {
        guard let top = column.last else { return card.rank == .king }
        return top.faceUp
            && top.isRed != card.isRed
            && top.rank.value == card.rank.value + 1
    }

    /// True when `cards` is a legal alternating-color descending run.
    public static func isValidRun(_ cards: [Card]) -> Bool {
        guard cards.allSatisfy(\.faceUp) else { return false }
        return zip(cards, cards.dropFirst()).allSatisfy { below, above in
            below.rank.value == above.rank.value + 1 && below.isRed != above.isRed
        }
    }

    public static func isLegal(_ state: GameState, _ move: Move) -> Bool {
        apply(state, move) != nil
    }

    /// Apply `move` to `state` with full validation; nil when illegal.
    public static func apply(_ state: GameState, _ move: Move) -> MoveResult? {
        switch move {
        case .draw: return applyDraw(state)
        case .recycle: return applyRecycle(state)
        case let .wasteToFoundation(f): return applyWasteToFoundation(state, f)
        case let .wasteToTableau(col): return applyWasteToTableau(state, col)
        case let .tableauToFoundation(col, f): return applyTableauToFoundation(state, col, f)
        case let .foundationToTableau(f, col): return applyFoundationToTableau(state, f, col)
        case let .tableauToTableau(from, cardIndex, to):
            return applyTableauToTableau(state, from, cardIndex, to)
        }
    }

    private static func applyDraw(_ state: GameState) -> MoveResult? {
        guard !state.stock.isEmpty else { return nil }
        let n = min(state.drawMode.count, state.stock.count)
        let drawn = state.stock.suffix(n)
        var next = state
        next.stock = Array(state.stock.dropLast(n))
        // Cards leave the top of the stock one at a time, so the top of the
        // stock ends up deepest in the newly drawn waste cards.
        next.waste = state.waste + drawn.reversed().map { $0.withFaceUp(true) }
        next.moveCount += 1
        return MoveResult(state: next, scoreDelta: 0, flippedCard: false, won: false)
    }

    private static func applyRecycle(_ state: GameState) -> MoveResult? {
        guard state.stock.isEmpty, !state.waste.isEmpty else { return nil }
        var next = state
        // Physically turning the waste pile over reverses its order, so
        // repeated passes cycle through the stock in a stable order.
        next.stock = Array(state.waste.map { $0.withFaceUp(false) }.reversed())
        next.waste = []
        next.moveCount += 1
        return MoveResult(state: next, scoreDelta: 0, flippedCard: false, won: false)
    }

    private static func applyWasteToFoundation(_ state: GameState, _ f: Int) -> MoveResult? {
        guard (0...3).contains(f), let card = state.waste.last else { return nil }
        guard canPlaceOnFoundation(card, state.foundations[f]) else { return nil }
        var next = state
        next.waste = Array(state.waste.dropLast())
        next.foundations[f].append(card.withFaceUp(true))
        next.moveCount += 1
        return MoveResult(
            state: next,
            scoreDelta: Scoring.cardToFoundation,
            flippedCard: false,
            won: next.isWon
        )
    }

    private static func applyWasteToTableau(_ state: GameState, _ col: Int) -> MoveResult? {
        guard (0...6).contains(col), let card = state.waste.last else { return nil }
        guard canPlaceOnTableau(card, state.tableau[col]) else { return nil }
        var next = state
        next.waste = Array(state.waste.dropLast())
        next.tableau[col].append(card.withFaceUp(true))
        next.moveCount += 1
        return MoveResult(state: next, scoreDelta: 0, flippedCard: false, won: false)
    }

    private static func applyTableauToFoundation(_ state: GameState, _ col: Int, _ f: Int) -> MoveResult? {
        guard (0...6).contains(col), (0...3).contains(f) else { return nil }
        guard let card = state.tableau[col].last, card.faceUp else { return nil }
        guard canPlaceOnFoundation(card, state.foundations[f]) else { return nil }
        let (remaining, flipped) = flipTopIfNeeded(Array(state.tableau[col].dropLast()))
        var next = state
        next.tableau[col] = remaining
        next.foundations[f].append(card)
        next.moveCount += 1
        return MoveResult(
            state: next,
            scoreDelta: Scoring.cardToFoundation,
            flippedCard: flipped,
            won: next.isWon
        )
    }

    private static func applyFoundationToTableau(_ state: GameState, _ f: Int, _ col: Int) -> MoveResult? {
        guard (0...3).contains(f), (0...6).contains(col) else { return nil }
        guard let card = state.foundations[f].last else { return nil }
        guard canPlaceOnTableau(card, state.tableau[col]) else { return nil }
        var next = state
        next.foundations[f] = Array(state.foundations[f].dropLast())
        next.tableau[col].append(card.withFaceUp(true))
        next.moveCount += 1
        return MoveResult(
            state: next,
            scoreDelta: Scoring.cardOffFoundation,
            flippedCard: false,
            won: false
        )
    }

    private static func applyTableauToTableau(
        _ state: GameState, _ from: Int, _ cardIndex: Int, _ to: Int
    ) -> MoveResult? {
        guard (0...6).contains(from), (0...6).contains(to), from != to else { return nil }
        let source = state.tableau[from]
        guard source.indices.contains(cardIndex) else { return nil }
        let moving = Array(source[cardIndex...])
        guard isValidRun(moving), let head = moving.first else { return nil }
        guard canPlaceOnTableau(head, state.tableau[to]) else { return nil }
        let (remaining, flipped) = flipTopIfNeeded(Array(source[..<cardIndex]))
        var next = state
        next.tableau[from] = remaining
        next.tableau[to] = state.tableau[to] + moving
        next.moveCount += 1
        return MoveResult(state: next, scoreDelta: 0, flippedCard: flipped, won: false)
    }

    // ------------------------------------------------------------------
    // Move enumeration, hints and auto-complete
    // ------------------------------------------------------------------

    /// Every legal move, with no judgement about usefulness.
    public static func legalMoves(_ state: GameState) -> [Move] {
        var moves: [Move] = []
        for col in 0...6 {
            for f in 0...3 {
                let move = Move.tableauToFoundation(column: col, foundation: f)
                if isLegal(state, move) { moves.append(move) }
            }
        }
        for f in 0...3 {
            let move = Move.wasteToFoundation(foundation: f)
            if isLegal(state, move) { moves.append(move) }
        }
        for from in 0...6 {
            let source = state.tableau[from]
            for cardIndex in source.indices where source[cardIndex].faceUp {
                for to in 0...6 {
                    let move = Move.tableauToTableau(
                        fromColumn: from, cardIndex: cardIndex, toColumn: to
                    )
                    if isLegal(state, move) { moves.append(move) }
                }
            }
        }
        for col in 0...6 {
            let move = Move.wasteToTableau(column: col)
            if isLegal(state, move) { moves.append(move) }
        }
        for f in 0...3 {
            for col in 0...6 {
                let move = Move.foundationToTableau(foundation: f, column: col)
                if isLegal(state, move) { moves.append(move) }
            }
        }
        if isLegal(state, .draw) { moves.append(.draw) }
        if isLegal(state, .recycle) { moves.append(.recycle) }
        return moves
    }

    /// Productive moves, most valuable first. The UI shows the first one
    /// and cycles through the rest on repeated hint requests.
    public static func hints(_ state: GameState) -> [Move] {
        let all = legalMoves(state)
        let toFoundation = all.filter {
            if case .tableauToFoundation = $0 { return true }
            if case .wasteToFoundation = $0 { return true }
            return false
        }
        let revealing = all
            .compactMap { move -> (Move, Int)? in
                guard case let .tableauToTableau(from, cardIndex, _) = move,
                      cardIndex > 0,
                      !state.tableau[from][cardIndex - 1].faceUp else { return nil }
                return (move, state.tableau[from].filter { !$0.faceUp }.count)
            }
            // Prefer freeing the column that still hides the most cards;
            // `enumerated` keeps equal-ranked moves in discovery order.
            .enumerated()
            .sorted { lhs, rhs in
                lhs.element.1 == rhs.element.1
                    ? lhs.offset < rhs.offset
                    : lhs.element.1 > rhs.element.1
            }
            .map(\.element.0)
        let wasteToTableau = all.filter {
            if case .wasteToTableau = $0 { return true }
            return false
        }
        // A whole face-up column is only worth relocating when it frees a
        // column that still hides face-down cards -> covered by `revealing`.
        // Moving a full column with nothing underneath just shuffles cards,
        // so it is never suggested.
        let draw = all.filter { $0 == .draw || $0 == .recycle }

        var seen = Set<Move>()
        return (toFoundation + revealing + wasteToTableau + draw).filter { seen.insert($0).inserted }
    }

    /// Auto-complete is offered once nothing is hidden any more: stock and
    /// waste empty and every tableau card face up. From there a
    /// lowest-rank-first greedy strategy always finishes the game.
    public static func isAutoCompleteAvailable(_ state: GameState) -> Bool {
        !state.isWon
            && state.stock.isEmpty
            && state.waste.isEmpty
            && state.tableau.allSatisfy { $0.allSatisfy(\.faceUp) }
    }

    /// The next move auto-complete would play, or nil when done.
    public static func nextAutoCompleteMove(_ state: GameState) -> Move? {
        guard isAutoCompleteAvailable(state) else { return nil }
        var best: Move?
        var bestValue = Int.max
        for col in 0...6 {
            guard let card = state.tableau[col].last else { continue }
            for f in 0...3 where canPlaceOnFoundation(card, state.foundations[f]) {
                if card.rank.value < bestValue {
                    bestValue = card.rank.value
                    best = .tableauToFoundation(column: col, foundation: f)
                }
                break
            }
        }
        return best
    }

    private static func flipTopIfNeeded(_ pile: [Card]) -> ([Card], Bool) {
        guard let top = pile.last else { return (pile, false) }
        if top.faceUp { return (pile, false) }
        return (Array(pile.dropLast()) + [top.withFaceUp(true)], true)
    }
}
