import Foundation
import SolitaireEngine

/// Tap-to-play logic shared by the app board and the widget board.
///
/// Both surfaces use the same select-then-drop model as the Android
/// build. Because a widget cannot report where inside a column a tap
/// landed, tapping an already-selected column picks up one more card per
/// tap and then clears the selection.
public enum TapPlay {

    /// Apply one tap at `cursor`; returns the selection to keep for the
    /// next tap.
    @discardableResult
    public static func tap(
        session: SolitaireSession,
        selection: Selection?,
        cursor: Cursor,
        deepenOnRepeat: Bool,
        timestampMillis: Int64
    ) -> Selection? {
        let state = session.state

        if deepenOnRepeat,
           let selection,
           cursor.zone == .tableau,
           selection.zone == .tableau,
           selection.index == cursor.index {
            let pile = state.tableau[cursor.index]
            let maxDepth = Navigator.maxDepth(state, column: cursor.index)
            let currentDepth = pile.count - 1 - selection.cardIndex
            if currentDepth < maxDepth {
                var deeper = selection
                deeper.cardIndex -= 1
                return deeper
            }
            return nil
        }

        let activation = Navigator.activate(state, cursor, selection)
        if let move = activation.move {
            session.tryMove(move, timestampMillis: timestampMillis)
            return nil
        }
        return activation.selection
    }

    /// The "send to foundation" shortcut (double tap / keyboard F).
    @discardableResult
    public static func sendToFoundation(
        session: SolitaireSession,
        cursor: Cursor,
        timestampMillis: Int64
    ) -> Bool {
        guard let move = Navigator.autoFoundationMove(session.state, cursor) else { return false }
        return session.tryMove(move, timestampMillis: timestampMillis) != nil
    }
}
