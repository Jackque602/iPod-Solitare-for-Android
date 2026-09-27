import Foundation

public enum DrawMode: String, Codable, CaseIterable, Sendable {
    case drawOne = "DRAW_ONE"
    case drawThree = "DRAW_THREE"

    public var count: Int { self == .drawOne ? 1 : 3 }
}

/// Immutable snapshot of a Klondike game.
///
/// Pile ordering convention: for every pile the LAST element is the top
/// of the pile (the visible / playable card).
public struct GameState: Equatable, Sendable {
    public let seed: Int64
    public let drawMode: DrawMode
    public var stock: [Card]
    public var waste: [Card]
    public var foundations: [[Card]]
    public var tableau: [[Card]]
    public var moveCount: Int

    public init(
        seed: Int64,
        drawMode: DrawMode,
        stock: [Card],
        waste: [Card],
        foundations: [[Card]],
        tableau: [[Card]],
        moveCount: Int = 0
    ) {
        precondition(foundations.count == 4, "Klondike has exactly 4 foundations")
        precondition(tableau.count == 7, "Klondike has exactly 7 tableau columns")
        self.seed = seed
        self.drawMode = drawMode
        self.stock = stock
        self.waste = waste
        self.foundations = foundations
        self.tableau = tableau
        self.moveCount = moveCount
    }

    public var foundationCardCount: Int { foundations.reduce(0) { $0 + $1.count } }

    public var isWon: Bool { foundationCardCount == 52 }
}

/// Deterministic pseudo-random number generator (SplitMix64), implemented
/// here rather than using a platform RNG so a given seed always produces
/// exactly the same deal - on every device, every app version, and on
/// both iOS and Android.
public struct SeededRng {
    private var state: UInt64

    public init(seed: Int64) {
        state = UInt64(bitPattern: seed)
    }

    public mutating func nextLong() -> Int64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int64(bitPattern: z ^ (z >> 31))
    }

    public mutating func nextInt(_ bound: Int) -> Int {
        precondition(bound > 0, "bound must be positive")
        let value = UInt64(bitPattern: nextLong()) >> 1
        return Int(value % UInt64(bound))
    }
}

public enum Dealer {

    /// The full 52-card deck in a fixed canonical order.
    public static func standardDeck() -> [Card] {
        Suit.allCases.flatMap { suit in
            Rank.allCases.map { rank in Card(rank: rank, suit: suit) }
        }
    }

    /// Fisher-Yates shuffle driven entirely by `SeededRng` for determinism.
    public static func shuffledDeck(seed: Int64) -> [Card] {
        var deck = standardDeck()
        var rng = SeededRng(seed: seed)
        var i = deck.count - 1
        while i > 0 {
            let j = rng.nextInt(i + 1)
            deck.swapAt(i, j)
            i -= 1
        }
        return deck
    }

    /// Deal a new game: column N (0-based) receives N+1 cards with only the
    /// last face up; the remaining 24 cards form the stock.
    public static func deal(seed: Int64, drawMode: DrawMode) -> GameState {
        let deck = shuffledDeck(seed: seed)
        var index = 0
        var tableau: [[Card]] = []
        for column in 0...6 {
            var pile: [Card] = []
            for row in 0...column {
                pile.append(deck[index].withFaceUp(row == column))
                index += 1
            }
            tableau.append(pile)
        }
        // The next card of the deck must be the first one drawn, and the
        // stock keeps its top at the END of the list, so the remainder is
        // reversed.
        let stock = deck[index...].map { $0.withFaceUp(false) }.reversed()
        return GameState(
            seed: seed,
            drawMode: drawMode,
            stock: Array(stock),
            waste: [],
            foundations: Array(repeating: [], count: 4),
            tableau: tableau
        )
    }
}
