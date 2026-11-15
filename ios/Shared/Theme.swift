import SwiftUI
import SolitaireEngine

/// The two-tone palette the whole game draws with. Light mode is the
/// original black-on-white design; dark mode is its exact inverse, so the
/// card artwork keeps working without a second set of drawings.
public struct BoardPalette: Sendable {
    /// Marks, text and borders.
    public let ink: Color
    /// What sits behind the board.
    public let surface: Color
    /// A card's face.
    public let cardFace: Color
    /// Ink drawn on top of an inverted (ink-filled) card face.
    public let inverseInk: Color
    /// Secondary text.
    public let muted: Color
    /// The traditional-deck red, tuned for each appearance.
    public let red: Color

    public static let light = BoardPalette(
        ink: .black,
        surface: .white,
        cardFace: .white,
        inverseInk: .white,
        muted: Color(white: 0.45),
        // A deep playing-card red that still reads as red on a dim screen.
        red: Color(red: 0.75, green: 0.05, blue: 0.10)
    )

    public static let dark = BoardPalette(
        ink: .white,
        // Not pure black: a near-black surface keeps the white cards from
        // glaring and lets the card borders show.
        surface: Color(white: 0.07),
        cardFace: Color(white: 0.13),
        inverseInk: Color(white: 0.07),
        muted: Color(white: 0.62),
        // Lightened so red stays legible against a dark card face.
        red: Color(red: 1.0, green: 0.45, blue: 0.45)
    )

    public static func of(_ scheme: ColorScheme) -> BoardPalette {
        scheme == .dark ? .dark : .light
    }

    /// The ink a card's markings use, honouring the traditional-color
    /// style and the fully inverted red card.
    public func cardInk(for card: Card, style: SuitStyle) -> Color {
        if style == .inverted && card.isRed { return inverseInk }
        if style == .color && card.isRed { return red }
        return ink
    }

    /// The same, for a bare suit glyph with no card behind it.
    public func suitInk(for suit: Suit, style: SuitStyle) -> Color {
        style == .color && suit.isRed ? red : ink
    }
}

public extension Appearance {
    /// The scheme to force, or nil to follow the system - exactly what
    /// `preferredColorScheme` expects.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
