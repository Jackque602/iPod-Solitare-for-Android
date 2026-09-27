import SwiftUI
import SolitaireEngine

/// Card artwork, drawn with plain shapes and text so it stays crisp at
/// any size and reads clearly in the same monochrome language as the
/// Android build: black-bordered white cards, "red" suits told apart by
/// shape rather than color.
public enum CardMetrics {
    public static let aspect: CGFloat = 1.42
    public static func corner(for width: CGFloat) -> CGFloat { width * 0.11 }
}

private func suitText(_ suit: Suit, _ style: SuitStyle) -> String {
    style == .letters ? String(suit.letter) : String(suit.symbol)
}

/// One suit glyph in the player's chosen style.
public struct SuitGlyph: View {
    let suit: Suit
    let style: SuitStyle
    let size: CGFloat
    var ink: Color = .black

    public init(suit: Suit, style: SuitStyle, size: CGFloat, ink: Color = .black) {
        self.suit = suit
        self.style = style
        self.size = size
        self.ink = ink
    }

    public var body: some View {
        let text = suitText(suit, style)
        if style == .letters && suit.isRed {
            Text(text)
                .font(.system(size: size, weight: .bold, design: .default))
                .foregroundStyle(.white)
                .padding(.horizontal, size * 0.16)
                .background(Capsule().fill(.black))
        } else if style == .outline && suit.isRed {
            // A hollow glyph: a white symbol stroked with black behind it.
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    let angle = Double(i) / 8 * 2 * .pi
                    Text(text)
                        .font(.system(size: size, weight: .bold))
                        .foregroundStyle(ink)
                        .offset(
                            x: cos(angle) * size * 0.055,
                            y: sin(angle) * size * 0.055
                        )
                }
                Text(text)
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(ink == .black ? Color.white : Color.black)
            }
        } else {
            Text(text)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(ink)
        }
    }
}

public struct CardFace: View {
    let card: Card
    let width: CGFloat
    let style: SuitStyle

    public init(card: Card, width: CGFloat, style: SuitStyle) {
        self.card = card
        self.width = width
        self.style = style
    }

    public var body: some View {
        // In the inverted style the entire red card face is black with
        // white markings; a thin white rim keeps stacked cards and the
        // selection outline readable.
        let inverted = style == .inverted && card.isRed
        let ink: Color = inverted ? .white : .black
        let height = width * CardMetrics.aspect
        let corner = CardMetrics.corner(for: width)

        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(.white)
            if inverted {
                RoundedRectangle(cornerRadius: corner * 0.8)
                    .fill(.black)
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
        .overlay(RoundedRectangle(cornerRadius: corner).stroke(.black, lineWidth: width * 0.035))
        .contentShape(Rectangle())
    }
}

/// Face-down card: a diagonal hatch, readable at any size.
public struct CardBack: View {
    let width: CGFloat
    var badge: String?

    public init(width: CGFloat, badge: String? = nil) {
        self.width = width
        self.badge = badge
    }

    public var body: some View {
        let height = width * CardMetrics.aspect
        let corner = CardMetrics.corner(for: width)
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(.white)
            Canvas { context, size in
                var x = -size.height
                while x < size.width {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                    context.stroke(path, with: .color(.black), lineWidth: max(1, width * 0.02))
                    x += width * 0.16
                }
            }
            .padding(width * 0.08)
            if let badge {
                Text(badge)
                    .font(.system(size: width * 0.28, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, width * 0.06)
                    .background(.white)
            }
        }
        .frame(width: width, height: height)
        .overlay(RoundedRectangle(cornerRadius: corner).stroke(.black, lineWidth: width * 0.035))
        .contentShape(Rectangle())
    }
}

/// Empty pile slot with an optional label ("A" on foundations).
public struct EmptySlot: View {
    let width: CGFloat
    var label: String = ""

    public init(width: CGFloat, label: String = "") {
        self.width = width
        self.label = label
    }

    public var body: some View {
        let height = width * CardMetrics.aspect
        let corner = CardMetrics.corner(for: width)
        ZStack {
            RoundedRectangle(cornerRadius: corner).fill(.white)
            if !label.isEmpty {
                Text(label)
                    .font(.system(size: width * 0.4, weight: .light))
                    .foregroundStyle(.black)
            }
        }
        .frame(width: width, height: height)
        .overlay(RoundedRectangle(cornerRadius: corner).stroke(.black, lineWidth: max(1, width * 0.02)))
        .contentShape(Rectangle())
    }
}

public extension View {
    /// Thick solid outline: the keyboard cursor.
    func cursorHighlight(_ show: Bool, width: CGFloat) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: CardMetrics.corner(for: width))
                .stroke(.black, lineWidth: show ? width * 0.09 : 0)
        )
    }

    /// Dashed outline: a picked-up card or run.
    func selectionHighlight(_ show: Bool, width: CGFloat) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: CardMetrics.corner(for: width))
                .stroke(
                    .black,
                    style: StrokeStyle(
                        lineWidth: show ? width * 0.07 : 0,
                        dash: [width * 0.14, width * 0.1]
                    )
                )
        )
    }
}
