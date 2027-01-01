import SwiftUI
import SolitaireEngine

/// The palette the whole game draws with. Light mode is the original
/// black-on-white design; dark mode is its exact inverse, so the card
/// artwork keeps working without a second set of drawings. The classic
/// pair lays the same cards on a green table instead.
///
/// `ink` and `cardInk` are separate because the two are not always the
/// same tone: on the green table the chrome is drawn to read against the
/// felt while the cards stay black-on-white, the way a real deck looks.
/// (Android's copy of this also carries panel colours; it needs them for
/// its own dialogs, where this build uses native SwiftUI lists.)
public struct BoardPalette: Sendable {
    /// Chrome over the table: status text, buttons, slot outlines.
    public let ink: Color
    /// What sits behind the board.
    public let surface: Color
    /// A card's face.
    public let cardFace: Color
    /// The default ink for a card's markings and border.
    public let cardInk: Color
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
        cardInk: .black,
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
        cardInk: .white,
        inverseInk: Color(white: 0.07),
        muted: Color(white: 0.62),
        // Lightened so red stays legible against a dark card face.
        red: Color(red: 1.0, green: 0.45, blue: 0.45)
    )

    /// Green felt, white cards with black pips and red hearts and
    /// diamonds.
    public static let classicLight = BoardPalette(
        // White chrome on the felt: black would disappear into it.
        ink: .white,
        surface: Color(red: 0.24, green: 0.56, blue: 0.25),
        cardFace: .white,
        cardInk: .black,
        inverseInk: .white,
        muted: Color(white: 0.45),
        red: Color(red: 0.75, green: 0.05, blue: 0.10)
    )

    /// The same table at night. The felt deepens and the cards go with
    /// it: a traditional face is mostly white, and seven columns of it is
    /// a lot of light to put on a dark screen. The pips keep their own
    /// colours against the darker face - black suits turn pale, red
    /// suits lighten just enough to stay red rather than pink.
    public static let classicDark = BoardPalette(
        ink: .white,
        surface: Color(red: 0.11, green: 0.37, blue: 0.13),
        cardFace: Color(white: 0.12),
        cardInk: Color(white: 0.925),
        inverseInk: Color(white: 0.12),
        muted: Color(white: 0.62),
        red: Color(red: 1.0, green: 0.42, blue: 0.42)
    )

    public static func of(_ scheme: ColorScheme) -> BoardPalette {
        scheme == .dark ? .dark : .light
    }

    /// The palette for an appearance and a card style together.
    public static func of(_ scheme: ColorScheme, style: SuitStyle) -> BoardPalette {
        let dark = scheme == .dark
        if style == .classic { return dark ? .classicDark : .classicLight }
        return dark ? .dark : .light
    }

    /// The ink a card's markings use, honouring the red-in-red styles and
    /// the fully inverted red card.
    public func inkFor(card: Card, style: SuitStyle) -> Color {
        if style == .inverted && card.isRed { return inverseInk }
        if style.usesRedInk && card.isRed { return red }
        return cardInk
    }

    /// The same, for a bare suit glyph with no card behind it.
    public func inkFor(suit: Suit, style: SuitStyle) -> Color {
        style.usesRedInk && suit.isRed ? red : cardInk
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
