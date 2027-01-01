import CoreGraphics
import Foundation

/// The geometry of a traditional card face, in normalised coordinates:
/// 0...1 across the card's width and height, origin at the top-left.
///
/// This is a direct port of the Kotlin `CardArt`, and the two are kept in
/// step by `CardArtTests`. It lives in the engine for the same reason it
/// does there: three renderers have to agree on it, and coordinates are
/// the only part of a card that is neither a colour nor a platform
/// drawing call.
public enum CardArt {

    /// Where the pips sit on a number card.
    public static let leftColumn: CGFloat = 0.30
    public static let centreColumn: CGFloat = 0.50
    public static let rightColumn: CGFloat = 0.70

    /// One pip. `upsideDown` marks the pips in the lower half, which a
    /// real deck rotates so the card reads the same from either end.
    public struct Pip: Equatable {
        public let x: CGFloat
        public let y: CGFloat
        public let upsideDown: Bool

        public init(x: CGFloat, y: CGFloat, upsideDown: Bool = false) {
            self.x = x
            self.y = y
            self.upsideDown = upsideDown
        }
    }

    private static let top: CGFloat = 0.20
    private static let upper: CGFloat = 0.36
    private static let middle: CGFloat = 0.50
    private static let lower: CGFloat = 0.64
    private static let bottom: CGFloat = 0.80

    // The four-row spacing the nine and ten use down each outer column.
    private static let row1: CGFloat = 0.19
    private static let row2: CGFloat = 0.39
    private static let row3: CGFloat = 0.61
    private static let row4: CGFloat = 0.81

    private static func column(_ x: CGFloat, _ ys: [CGFloat]) -> [Pip] {
        ys.map { Pip(x: x, y: $0, upsideDown: $0 > middle) }
    }

    private static func pair(_ ys: [CGFloat]) -> [Pip] {
        ys.flatMap { y in
            [
                Pip(x: leftColumn, y: y, upsideDown: y > middle),
                Pip(x: rightColumn, y: y, upsideDown: y > middle),
            ]
        }
    }

    /// The pips on the body of a card. Empty for the court cards, which
    /// carry a portrait instead; the ace's single pip is returned here
    /// too but is drawn much larger - see `acePipScale`.
    public static func pips(_ rank: Rank) -> [Pip] {
        switch rank {
        case .ace: return [Pip(x: centreColumn, y: middle)]
        case .two: return column(centreColumn, [top, bottom])
        case .three: return column(centreColumn, [top, middle, bottom])
        case .four: return pair([top, bottom])
        case .five: return pair([top, bottom]) + [Pip(x: centreColumn, y: middle)]
        case .six: return pair([top, middle, bottom])
        case .seven: return pair([top, middle, bottom]) + [Pip(x: centreColumn, y: upper)]
        case .eight:
            return pair([top, middle, bottom]) + [
                Pip(x: centreColumn, y: upper),
                Pip(x: centreColumn, y: lower, upsideDown: true),
            ]
        case .nine:
            return pair([row1, row2, row3, row4]) + [Pip(x: centreColumn, y: middle)]
        case .ten:
            return pair([row1, row2, row3, row4]) + [
                Pip(x: centreColumn, y: upper),
                Pip(x: centreColumn, y: lower, upsideDown: true),
            ]
        case .jack, .queen, .king: return []
        }
    }

    /// True when `rank` carries a portrait rather than pips.
    public static func isCourt(_ rank: Rank) -> Bool {
        rank == .jack || rank == .queen || rank == .king
    }

    /// A body pip, as a fraction of the card's width.
    public static let pipScale: CGFloat = 0.20

    /// The ace's single pip is drawn far larger than the rest.
    public static let acePipScale: CGFloat = 0.46

    /// The rank text in the corner, as a fraction of the card's width.
    public static let cornerRankScale: CGFloat = 0.26

    /// The pip beside it, which sits a little smaller.
    public static let cornerPipScale: CGFloat = 0.22

    /// Where the corner mark starts, as a fraction of width and height.
    public static let cornerX: CGFloat = 0.07
    public static let cornerY: CGFloat = 0.03

    // ------------------------------------------------------------------
    // Court cards
    // ------------------------------------------------------------------

    /// Which colour a court-card shape takes.
    public enum Role {
        /// The card's dark ink: outlines and the figure's features.
        case ink
        /// The suit's own colour - black suits ink, red suits red.
        case suit
        /// The card's background, for the figure's face and highlights.
        case face
    }

    /// One piece of a court figure. Coordinates are normalised like the
    /// pips. Filled shapes are solid; the rest are outlines.
    public enum Shape {
        case rect(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, role: Role, filled: Bool)
        case ellipse(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat, role: Role, filled: Bool)
        case polygon(points: [CGPoint], role: Role, filled: Bool)

        public var role: Role {
            switch self {
            case let .rect(_, _, _, _, role, _): return role
            case let .ellipse(_, _, _, _, role, _): return role
            case let .polygon(_, role, _): return role
            }
        }

        public var filled: Bool {
            switch self {
            case let .rect(_, _, _, _, _, filled): return filled
            case let .ellipse(_, _, _, _, _, filled): return filled
            case let .polygon(_, _, filled): return filled
            }
        }
    }

    /// The panel the portrait is framed in.
    private static let panel = Shape.rect(
        x: 0.13, y: 0.21, width: 0.74, height: 0.72, role: .ink, filled: false
    )

    /// Original court artwork, drawn from a handful of primitives rather
    /// than a bitmap so it stays crisp at any size and inverts cleanly in
    /// dark mode. It is this game's own figure in the traditional style -
    /// a crowned king and queen, a capped jack - not a copy of any
    /// existing deck's illustration.
    public static func court(_ rank: Rank) -> [Shape] {
        switch rank {
        case .king: return figure(headwear: crown(peaks: 3), beard: true)
        case .queen: return figure(headwear: crown(peaks: 5), hair: true)
        case .jack: return figure(headwear: cap())
        default: return []
        }
    }

    private static let headCX: CGFloat = 0.50
    private static let headCY: CGFloat = 0.465
    private static let headRX: CGFloat = 0.100
    private static let headRY: CGFloat = 0.115

    // The headband every court card wears, which the crown or cap sits on.
    private static let bandY: CGFloat = 0.318
    private static let bandH: CGFloat = 0.034

    private static func crown(peaks: Int) -> [Shape] {
        // A zigzag of `peaks` points rising from a solid band.
        let left = headCX - 0.130
        let right = headCX + 0.130
        let top = bandY - 0.068
        var points = [CGPoint(x: left, y: bandY)]
        let step = (right - left) / CGFloat(peaks)
        for i in 0..<peaks {
            points.append(CGPoint(x: left + step * (CGFloat(i) + 0.5), y: top))
            points.append(CGPoint(x: left + step * CGFloat(i + 1), y: bandY))
        }
        return [
            .polygon(points: points, role: .suit, filled: true),
            .rect(x: left, y: bandY, width: right - left, height: bandH, role: .suit, filled: true),
        ]
    }

    private static func cap() -> [Shape] {
        let left = headCX - 0.125
        let right = headCX + 0.125
        return [
            .polygon(
                points: [
                    CGPoint(x: left + 0.012, y: bandY),
                    CGPoint(x: right - 0.012, y: bandY),
                    CGPoint(x: right - 0.045, y: bandY - 0.050),
                    CGPoint(x: left + 0.055, y: bandY - 0.068),
                ],
                role: .suit,
                filled: true
            ),
            .rect(x: left, y: bandY, width: right - left, height: bandH, role: .suit, filled: true),
        ]
    }

    private static func figure(
        headwear: [Shape],
        beard: Bool = false,
        hair: Bool = false
    ) -> [Shape] {
        let shoulders: CGFloat = 0.630
        let bottom: CGFloat = 0.915
        let robe = Shape.polygon(
            points: [
                CGPoint(x: 0.300, y: shoulders),
                CGPoint(x: 0.700, y: shoulders),
                CGPoint(x: 0.855, y: bottom),
                CGPoint(x: 0.145, y: bottom),
            ],
            role: .suit,
            filled: true
        )
        // A light collar band across the top of the robe, and a neck
        // bridging it to the head. Both are in the card's own colour, so
        // they read as highlights in either appearance.
        let collar = Shape.rect(
            x: 0.300, y: shoulders, width: 0.400, height: 0.030, role: .face, filled: true
        )
        let neck = Shape.rect(
            x: 0.455, y: 0.545, width: 0.090, height: 0.092, role: .face, filled: true
        )
        let head = Shape.ellipse(
            cx: headCX, cy: headCY, rx: headRX, ry: headRY, role: .face, filled: true
        )
        let headOutline = Shape.ellipse(
            cx: headCX, cy: headCY, rx: headRX, ry: headRY, role: .ink, filled: false
        )
        let eyes: [Shape] = [
            .ellipse(cx: headCX - 0.038, cy: headCY - 0.028, rx: 0.0100, ry: 0.0125, role: .ink, filled: true),
            .ellipse(cx: headCX + 0.038, cy: headCY - 0.028, rx: 0.0100, ry: 0.0125, role: .ink, filled: true),
        ]
        let hairLocks: [Shape] = hair ? [
            .ellipse(cx: headCX - 0.098, cy: headCY + 0.035, rx: 0.038, ry: 0.080, role: .suit, filled: true),
            .ellipse(cx: headCX + 0.098, cy: headCY + 0.035, rx: 0.038, ry: 0.080, role: .suit, filled: true),
        ] : []
        let mouth: Shape = beard
            // A short beard hanging from the chin: it frames the face
            // rather than covering it.
            ? .polygon(
                points: [
                    CGPoint(x: headCX - 0.054, y: headCY + 0.042),
                    CGPoint(x: headCX + 0.054, y: headCY + 0.042),
                    CGPoint(x: headCX + 0.028, y: headCY + 0.120),
                    CGPoint(x: headCX - 0.028, y: headCY + 0.120),
                ],
                role: .ink,
                filled: true
            )
            : .rect(x: headCX - 0.023, y: headCY + 0.045, width: 0.046, height: 0.009, role: .ink, filled: true)

        return [panel, robe, collar, neck] + hairLocks
            + [head, headOutline] + eyes + [mouth] + headwear
    }
}
