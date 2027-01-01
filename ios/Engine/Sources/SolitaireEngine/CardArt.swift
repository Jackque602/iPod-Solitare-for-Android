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
    private static let headCY: CGFloat = 0.45
    private static let headRX: CGFloat = 0.11
    private static let headRY: CGFloat = 0.125

    private static func crown(peaks: Int) -> [Shape] {
        // A zigzag band: `peaks` points rising from a flat base.
        let left = headCX - headRX * 1.15
        let right = headCX + headRX * 1.15
        let base = headCY - headRY * 0.72
        let top = base - 0.075
        var points = [CGPoint(x: left, y: base)]
        let step = (right - left) / CGFloat(peaks)
        for i in 0..<peaks {
            points.append(CGPoint(x: left + step * (CGFloat(i) + 0.5), y: top))
            points.append(CGPoint(x: left + step * CGFloat(i + 1), y: base))
        }
        return [.polygon(points: points, role: .suit, filled: true)]
    }

    private static func cap() -> [Shape] {
        let left = headCX - headRX * 1.1
        let right = headCX + headRX * 1.1
        let base = headCY - headRY * 0.7
        return [
            .polygon(
                points: [
                    CGPoint(x: left, y: base),
                    CGPoint(x: right, y: base),
                    CGPoint(x: right - 0.02, y: base - 0.055),
                    CGPoint(x: left + 0.05, y: base - 0.07),
                ],
                role: .suit,
                filled: true
            )
        ]
    }

    private static func figure(
        headwear: [Shape],
        beard: Bool = false,
        hair: Bool = false
    ) -> [Shape] {
        let shoulders: CGFloat = 0.60
        let bottom: CGFloat = 0.90
        let robe = Shape.polygon(
            points: [
                CGPoint(x: headCX - 0.085, y: shoulders),
                CGPoint(x: headCX + 0.085, y: shoulders),
                CGPoint(x: 0.80, y: bottom),
                CGPoint(x: 0.20, y: bottom),
            ],
            role: .suit,
            filled: true
        )
        // A notched collar in the card's own colour, which reads as a
        // highlight on the robe in either appearance.
        let collar = Shape.polygon(
            points: [
                CGPoint(x: headCX - 0.05, y: shoulders),
                CGPoint(x: headCX + 0.05, y: shoulders),
                CGPoint(x: headCX, y: shoulders + 0.07),
            ],
            role: .face,
            filled: true
        )
        let head = Shape.ellipse(
            cx: headCX, cy: headCY, rx: headRX, ry: headRY, role: .face, filled: true
        )
        let headOutline = Shape.ellipse(
            cx: headCX, cy: headCY, rx: headRX, ry: headRY, role: .ink, filled: false
        )
        let eyes: [Shape] = [
            .ellipse(cx: headCX - 0.042, cy: headCY - 0.015, rx: 0.011, ry: 0.013, role: .ink, filled: true),
            .ellipse(cx: headCX + 0.042, cy: headCY - 0.015, rx: 0.011, ry: 0.013, role: .ink, filled: true),
        ]
        var extras: [Shape] = []
        if hair {
            // Two locks either side of the face.
            extras.append(.ellipse(cx: headCX - headRX, cy: headCY + 0.02, rx: 0.03, ry: 0.06, role: .suit, filled: true))
            extras.append(.ellipse(cx: headCX + headRX, cy: headCY + 0.02, rx: 0.03, ry: 0.06, role: .suit, filled: true))
        }
        if beard {
            extras.append(
                .polygon(
                    points: [
                        CGPoint(x: headCX - 0.07, y: headCY + 0.045),
                        CGPoint(x: headCX + 0.07, y: headCY + 0.045),
                        CGPoint(x: headCX, y: headCY + 0.145),
                    ],
                    role: .ink,
                    filled: true
                )
            )
        }
        return [panel, robe, collar] + extras + [head, headOutline] + eyes + headwear
    }
}
