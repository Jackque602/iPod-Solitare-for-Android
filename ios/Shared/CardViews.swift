import SwiftUI
import SolitaireEngine

/// Card artwork, drawn with plain shapes and text so it stays crisp at
/// any size. The design is the same two-tone language as the Android
/// build - ink-bordered faces, "red" suits told apart by shape - and it
/// flips wholesale in dark mode because every colour comes from the
/// `BoardPalette` rather than being hard-coded.
public enum CardMetrics {
    public static let aspect: CGFloat = 1.42
    public static func corner(for width: CGFloat) -> CGFloat { width * 0.11 }
}

private func suitText(_ suit: Suit, _ style: SuitStyle) -> String {
    style == .letters ? String(suit.letter) : String(suit.symbol)
}

/// One suit glyph in the player's chosen style.
public struct SuitGlyph: View {
    @Environment(\.colorScheme) private var scheme

    let suit: Suit
    let style: SuitStyle
    let size: CGFloat
    /// Overrides the palette's ink (used on an inverted card face).
    var ink: Color?

    public init(suit: Suit, style: SuitStyle, size: CGFloat, ink: Color? = nil) {
        self.suit = suit
        self.style = style
        self.size = size
        self.ink = ink
    }

    public var body: some View {
        let palette = BoardPalette.of(scheme, style: style)
        let text = suitText(suit, style)
        let resolved = ink ?? palette.inkFor(suit: suit, style: style)

        if style == .letters && suit.isRed {
            // A reversed badge: the surface colour on an ink pill.
            Text(text)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(palette.cardFace)
                .padding(.horizontal, size * 0.16)
                .background(Capsule().fill(palette.cardInk))
        } else if style == .outline && suit.isRed {
            // A hollow glyph: the face colour ringed by ink.
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    let angle = Double(i) / 8 * 2 * .pi
                    Text(text)
                        .font(.system(size: size, weight: .bold))
                        .foregroundStyle(resolved)
                        .offset(
                            x: cos(angle) * size * 0.055,
                            y: sin(angle) * size * 0.055
                        )
                }
                Text(text)
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(palette.cardFace)
            }
        } else {
            Text(text)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(resolved)
        }
    }
}

public struct CardFace: View {
    @Environment(\.colorScheme) private var scheme

    let card: Card
    let width: CGFloat
    let style: SuitStyle

    public init(card: Card, width: CGFloat, style: SuitStyle) {
        self.card = card
        self.width = width
        self.style = style
    }

    public var body: some View {
        let palette = BoardPalette.of(scheme, style: style)
        // In the inverted style the whole red card face is filled with ink
        // and the markings are drawn in the face colour - which means in
        // dark mode it becomes a light card among dark ones. A thin rim of
        // the face colour keeps stacked cards and the selection outline
        // readable either way.
        let inverted = style == .inverted && card.isRed
        let ink = palette.inkFor(card: card, style: style)
        let height = width * CardMetrics.aspect
        let corner = CardMetrics.corner(for: width)

        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(palette.cardFace)
            if inverted {
                RoundedRectangle(cornerRadius: corner * 0.8)
                    .fill(palette.cardInk)
                    .padding(width * 0.06)
            }
            VStack(alignment: .center, spacing: -width * 0.04) {
                Text(card.rank.label)
                    .font(.system(size: width * 0.34, weight: .bold))
                    .foregroundStyle(ink)
                SuitGlyph(suit: card.suit, style: style, size: width * 0.30, ink: ink)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, width * 0.09)
            .padding(.top, width * 0.05)

            SuitGlyph(suit: card.suit, style: style, size: width * 0.5, ink: ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, width * 0.1)
                .padding(.bottom, width * 0.06)
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: corner)
                .stroke(palette.cardInk, lineWidth: width * 0.035)
        )
        .contentShape(Rectangle())
    }
}

/// Face-down card: a diagonal hatch, readable at any size.
public struct CardBack: View {
    @Environment(\.colorScheme) private var scheme

    let width: CGFloat
    let style: SuitStyle
    var badge: String?

    public init(width: CGFloat, style: SuitStyle, badge: String? = nil) {
        self.width = width
        self.style = style
        self.badge = badge
    }

    public var body: some View {
        let palette = BoardPalette.of(scheme, style: style)
        let height = width * CardMetrics.aspect
        let corner = CardMetrics.corner(for: width)
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(palette.cardFace)
            Canvas { context, size in
                var x = -size.height
                while x < size.width {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                    context.stroke(path, with: .color(palette.cardInk), lineWidth: max(1, width * 0.02))
                    x += width * 0.16
                }
            }
            .padding(width * 0.08)
            if let badge {
                Text(badge)
                    .font(.system(size: width * 0.28, weight: .bold))
                    .foregroundStyle(palette.cardInk)
                    .padding(.horizontal, width * 0.06)
                    .background(palette.cardFace)
            }
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: corner)
                .stroke(palette.cardInk, lineWidth: width * 0.035)
        )
        .contentShape(Rectangle())
    }
}

/// Empty pile slot with an optional label ("A" on foundations).
public struct EmptySlot: View {
    @Environment(\.colorScheme) private var scheme

    let width: CGFloat
    let style: SuitStyle
    var label: String = ""

    public init(width: CGFloat, style: SuitStyle, label: String = "") {
        self.width = width
        self.style = style
        self.label = label
    }

    public var body: some View {
        let palette = BoardPalette.of(scheme, style: style)
        let height = width * CardMetrics.aspect
        let corner = CardMetrics.corner(for: width)
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(palette.surface)
            if !label.isEmpty {
                Text(label)
                    .font(.system(size: width * 0.4, weight: .light))
                    .foregroundStyle(palette.ink)
            }
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: corner)
                .stroke(palette.ink, lineWidth: max(1, width * 0.02))
        )
        .contentShape(Rectangle())
    }
}

/// Draws the cursor and selection outlines over a card. They take the
/// card's ink, not the chrome ink: on the classic green table the chrome
/// is white, which would vanish against a white card face.
private struct HighlightModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let width: CGFloat
    let style: SuitStyle
    let lineWidth: CGFloat
    let dash: [CGFloat]?

    func body(content: Content) -> some View {
        content.overlay(
            RoundedRectangle(cornerRadius: CardMetrics.corner(for: width))
                .stroke(
                    BoardPalette.of(scheme, style: style).cardInk,
                    style: StrokeStyle(lineWidth: lineWidth, dash: dash ?? [])
                )
        )
    }
}

public extension View {
    /// Thick solid outline: the keyboard cursor.
    func cursorHighlight(_ show: Bool, width: CGFloat, style: SuitStyle) -> some View {
        modifier(HighlightModifier(
            width: width,
            style: style,
            lineWidth: show ? width * 0.09 : 0,
            dash: nil
        ))
    }

    /// Dashed outline: a picked-up card or run.
    func selectionHighlight(_ show: Bool, width: CGFloat, style: SuitStyle) -> some View {
        modifier(HighlightModifier(
            width: width,
            style: style,
            lineWidth: show ? width * 0.07 : 0,
            dash: [width * 0.14, width * 0.1]
        ))
    }
}
