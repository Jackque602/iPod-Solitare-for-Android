import Foundation

/// The interactive areas of the board.
public enum Zone: String, Codable, Sendable {
    case stock = "STOCK"
    case waste = "WASTE"
    case foundation = "FOUNDATION"
    case tableau = "TABLEAU"
}

/// Keyboard/touch cursor. `index` is the foundation number (0-3) or
/// tableau column (0-6); `depth` is only used on the tableau and counts
/// how many extra cards above the top card are included when picking up a
/// run (0 = just the top card).
public struct Cursor: Equatable, Codable, Sendable {
    public var zone: Zone
    public var index: Int
    public var depth: Int

    public init(zone: Zone, index: Int = 0, depth: Int = 0) {
        self.zone = zone
        self.index = index
        self.depth = depth
    }
}

/// A picked-up card or run waiting for a destination.
public struct Selection: Equatable, Codable, Sendable {
    public var zone: Zone
    public var index: Int
    public var cardIndex: Int

    public init(zone: Zone, index: Int = 0, cardIndex: Int = 0) {
        self.zone = zone
        self.index = index
        self.cardIndex = cardIndex
    }
}

public enum Direction: Sendable { case left, right, up, down }

/// What activating the cursor should do: play a move, change the
/// selection, or clear it.
public struct Activation: Equatable, Sendable {
    public let move: Move?
    public let selection: Selection?

    public init(move: Move? = nil, selection: Selection? = nil) {
        self.move = move
        self.selection = selection
    }
}

/// Pure cursor-navigation and selection model, shared by touch and
/// keyboard so both behave identically. The top row lays out as columns
/// 0..6: foundations 0-3, (gap), stock, waste; the tableau row has
/// columns 0..6.
public enum Navigator {

    /// Length of the movable face-up run on top of a tableau column.
    public static func faceUpRunLength(_ state: GameState, column: Int) -> Int {
        let pile = state.tableau[column]
        var count = 0
        for i in stride(from: pile.count - 1, through: 0, by: -1) {
            let card = pile[i]
            if !card.faceUp { break }
            if i < pile.count - 1 {
                let above = pile[i + 1]
                if card.rank.value != above.rank.value + 1 || card.isRed == above.isRed { break }
            }
            count += 1
        }
        return count
    }

    public static func maxDepth(_ state: GameState, column: Int) -> Int {
        max(faceUpRunLength(state, column: column) - 1, 0)
    }

    private static func topSlot(forColumn column: Int) -> Cursor {
        switch column {
        case 0, 1, 2, 3: return Cursor(zone: .foundation, index: column)
        case 4, 5: return Cursor(zone: .stock)
        default: return Cursor(zone: .waste)
        }
    }

    private static func column(forTopSlot cursor: Cursor) -> Int {
        switch cursor.zone {
        case .foundation: return cursor.index
        case .stock: return 5
        case .waste: return 6
        case .tableau: return cursor.index
        }
    }

    public static func move(_ state: GameState, _ cursor: Cursor, _ direction: Direction) -> Cursor {
        switch direction {
        case .left, .right:
            let delta = direction == .left ? -1 : 1
            if cursor.zone == .tableau {
                return Cursor(zone: .tableau, index: (cursor.index + delta + 7) % 7)
            }
            // Top row positions: 0..3 = foundations, 4 = stock, 5 = waste.
            let position: Int
            switch cursor.zone {
            case .foundation: position = cursor.index
            case .stock: position = 4
            default: position = 5
            }
            let next = (position + delta + 6) % 6
            switch next {
            case 4: return Cursor(zone: .stock)
            case 5: return Cursor(zone: .waste)
            default: return Cursor(zone: .foundation, index: next)
            }
        case .up:
            guard cursor.zone == .tableau else { return cursor }
            if cursor.depth < maxDepth(state, column: cursor.index) {
                var next = cursor
                next.depth += 1
                return next
            }
            return topSlot(forColumn: cursor.index)
        case .down:
            if cursor.zone == .tableau {
                guard cursor.depth > 0 else { return cursor }
                var next = cursor
                next.depth -= 1
                return next
            }
            return Cursor(zone: .tableau, index: column(forTopSlot: cursor))
        }
    }

    /// Confirm/tap at `cursor` with an optional existing `selection`.
    public static func activate(
        _ state: GameState, _ cursor: Cursor, _ selection: Selection?
    ) -> Activation {
        guard let selection else { return select(state, cursor) }

        if let move = moveFor(state, selection: selection, cursor: cursor),
           Klondike.isLegal(state, move) {
            return Activation(move: move)
        }
        // Not a legal drop: tapping the source again clears the selection,
        // anything else selectable becomes the new selection.
        let newSelection = select(state, cursor).selection
        return newSelection == selection ? Activation() : Activation(selection: newSelection)
    }

    private static func select(_ state: GameState, _ cursor: Cursor) -> Activation {
        switch cursor.zone {
        case .stock:
            if !state.stock.isEmpty { return Activation(move: .draw) }
            if !state.waste.isEmpty { return Activation(move: .recycle) }
            return Activation()
        case .waste:
            return state.waste.isEmpty
                ? Activation()
                : Activation(selection: Selection(zone: .waste))
        case .foundation:
            return state.foundations[cursor.index].isEmpty
                ? Activation()
                : Activation(selection: Selection(zone: .foundation, index: cursor.index))
        case .tableau:
            let pile = state.tableau[cursor.index]
            guard !pile.isEmpty else { return Activation() }
            let depth = min(cursor.depth, maxDepth(state, column: cursor.index))
            return Activation(
                selection: Selection(
                    zone: .tableau, index: cursor.index, cardIndex: pile.count - 1 - depth
                )
            )
        }
    }

    /// Translate a selection + destination cursor into a concrete move.
    public static func moveFor(
        _ state: GameState, selection: Selection, cursor: Cursor
    ) -> Move? {
        switch selection.zone {
        case .waste:
            switch cursor.zone {
            case .foundation: return .wasteToFoundation(foundation: cursor.index)
            case .tableau: return .wasteToTableau(column: cursor.index)
            default: return nil
            }
        case .foundation:
            guard cursor.zone == .tableau else { return nil }
            return .foundationToTableau(foundation: selection.index, column: cursor.index)
        case .tableau:
            switch cursor.zone {
            case .foundation:
                guard selection.cardIndex == state.tableau[selection.index].count - 1 else { return nil }
                return .tableauToFoundation(column: selection.index, foundation: cursor.index)
            case .tableau:
                return .tableauToTableau(
                    fromColumn: selection.index,
                    cardIndex: selection.cardIndex,
                    toColumn: cursor.index
                )
            default: return nil
            }
        case .stock:
            return nil
        }
    }

    /// The move the "send to foundation" shortcut (or a double tap) should
    /// play for the top card at `cursor`: the first legal foundation.
    public static func autoFoundationMove(_ state: GameState, _ cursor: Cursor) -> Move? {
        let candidates: [Move]
        switch cursor.zone {
        case .waste: candidates = (0...3).map { .wasteToFoundation(foundation: $0) }
        case .tableau: candidates = (0...3).map { .tableauToFoundation(column: cursor.index, foundation: $0) }
        default: candidates = []
        }
        return candidates.first { Klondike.isLegal(state, $0) }
    }

    /// Keep the cursor valid after the state changed under it.
    public static func clamp(_ state: GameState, _ cursor: Cursor) -> Cursor {
        guard cursor.zone == .tableau else { return cursor }
        var next = cursor
        next.depth = min(max(cursor.depth, 0), maxDepth(state, column: cursor.index))
        return next
    }

    /// Drop a stored selection that no longer matches the position.
    public static func sanitize(_ state: GameState, _ selection: Selection?) -> Selection? {
        guard let selection else { return nil }
        switch selection.zone {
        case .stock:
            return nil
        case .waste:
            return (!state.waste.isEmpty && selection.cardIndex == 0) ? selection : nil
        case .foundation:
            guard (0...3).contains(selection.index),
                  !state.foundations[selection.index].isEmpty,
                  selection.cardIndex == 0 else { return nil }
            return selection
        case .tableau:
            guard (0...6).contains(selection.index) else { return nil }
            let pile = state.tableau[selection.index]
            guard pile.indices.contains(selection.cardIndex) else { return nil }
            let depth = pile.count - 1 - selection.cardIndex
            return depth <= maxDepth(state, column: selection.index) ? selection : nil
        }
    }
}
