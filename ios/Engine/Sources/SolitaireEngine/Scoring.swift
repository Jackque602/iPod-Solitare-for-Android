import Foundation

/// Original iPod click-wheel Solitaire money scoring (cumulative Vegas
/// style).
///
/// - Starting ANY new deal (including restarting the current one) costs $52.
/// - Every card moved onto a foundation earns $5.
/// - Moving a card back off a foundation returns the $5.
/// - Completing a game therefore nets 52 x $5 - $52 = +$208.
/// - The balance is cumulative across games, persists forever and may go
///   negative. It is a score, not currency: no betting, banking or
///   gambling.
public enum Scoring {
    public static let newDeal = -52
    public static let cardToFoundation = 5
    public static let cardOffFoundation = -5

    /// Net result of a fully completed game: -52 + 52 * 5 = +208.
    public static let winNet = newDeal + 52 * cardToFoundation

    /// The current deal's own score: the $52 buy-in plus foundation earnings.
    public static func gameScore(_ state: GameState) -> Int {
        newDeal + cardToFoundation * state.foundationCardCount
    }
}
