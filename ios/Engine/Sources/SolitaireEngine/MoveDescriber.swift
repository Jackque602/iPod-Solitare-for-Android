import Foundation

/// Short human-readable descriptions of moves, used by the hint display.
public enum MoveDescriber {

    private static func label(_ card: Card) -> String {
        "\(card.rank.label)\(card.suit.symbol)"
    }

    public static func describe(_ state: GameState, _ move: Move) -> String {
        switch move {
        case .draw:
            return "Draw from the stock"
        case .recycle:
            return "Turn the waste over"
        case .wasteToFoundation:
            return state.waste.last.map { "\(label($0)) to the foundation" } ?? "Waste to foundation"
        case let .wasteToTableau(column):
            return state.waste.last.map { "\(label($0)) to column \(column + 1)" } ?? "Waste to tableau"
        case let .tableauToFoundation(column, _):
            return state.tableau[column].last.map { "\(label($0)) to the foundation" }
                ?? "Column \(column + 1) to foundation"
        case let .foundationToTableau(foundation, column):
            return state.foundations[foundation].last.map { "\(label($0)) back to column \(column + 1)" }
                ?? "Foundation to column \(column + 1)"
        case let .tableauToTableau(fromColumn, cardIndex, toColumn):
            let pile = state.tableau[fromColumn]
            if pile.indices.contains(cardIndex) {
                return "\(label(pile[cardIndex])) to column \(toColumn + 1)"
            }
            return "Column \(fromColumn + 1) to column \(toColumn + 1)"
        }
    }
}
