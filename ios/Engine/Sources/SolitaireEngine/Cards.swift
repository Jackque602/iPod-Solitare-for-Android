import Foundation

/// The four suits. "Red" suits are hearts and diamonds; on a monochrome
/// card design they are told apart by shape, not color (see `SuitStyle`).
///
/// The declaration order matches the Android engine's `Suit` enum, which
/// the deck builder depends on: change it and seeds stop dealing the same
/// game on both platforms.
public enum Suit: String, CaseIterable, Codable, Sendable {
    case spades = "S"
    case hearts = "H"
    case diamonds = "D"
    case clubs = "C"

    public var letter: Character { Character(rawValue) }

    public var symbol: Character {
        switch self {
        case .spades: return "\u{2660}"   // ♠
        case .hearts: return "\u{2665}"   // ♥
        case .diamonds: return "\u{2666}" // ♦
        case .clubs: return "\u{2663}"    // ♣
        }
    }

    public var isRed: Bool { self == .hearts || self == .diamonds }

    public static func from(letter: Character) -> Suit? {
        Suit(rawValue: String(letter).uppercased())
    }
}

/// Card ranks, ace low. Declaration order matters for the deck builder.
public enum Rank: Int, CaseIterable, Codable, Sendable {
    case ace = 1, two, three, four, five, six, seven, eight, nine, ten, jack, queen, king

    public var value: Int { rawValue }

    public var letter: Character {
        switch self {
        case .ace: return "A"
        case .ten: return "T"
        case .jack: return "J"
        case .queen: return "Q"
        case .king: return "K"
        default: return Character(String(rawValue))
        }
    }

    public var label: String {
        switch self {
        case .ace: return "A"
        case .ten: return "10"
        case .jack: return "J"
        case .queen: return "Q"
        case .king: return "K"
        default: return String(rawValue)
        }
    }

    public static func from(letter: Character) -> Rank? {
        let upper = Character(String(letter).uppercased())
        return Rank.allCases.first { $0.letter == upper }
    }
}

/// A single playing card, encoded compactly as a two-character code:
/// rank letter + suit letter, where the case of the suit letter carries
/// the face-up flag ("AS" = ace of spades face up, "As" = face down).
/// This is the exact wire format the Android app uses.
public struct Card: Hashable, Sendable {
    public let rank: Rank
    public let suit: Suit
    public let faceUp: Bool

    public init(rank: Rank, suit: Suit, faceUp: Bool = false) {
        self.rank = rank
        self.suit = suit
        self.faceUp = faceUp
    }

    public var isRed: Bool { suit.isRed }

    public func code() -> String {
        let suitChar = faceUp
            ? String(suit.letter).uppercased()
            : String(suit.letter).lowercased()
        return "\(rank.letter)\(suitChar)"
    }

    public func withFaceUp(_ faceUp: Bool) -> Card {
        Card(rank: rank, suit: suit, faceUp: faceUp)
    }

    public static func from(code: String) -> Card? {
        guard code.count == 2 else { return nil }
        let chars = Array(code)
        guard let rank = Rank.from(letter: chars[0]),
              let suit = Suit.from(letter: chars[1]) else { return nil }
        return Card(rank: rank, suit: suit, faceUp: chars[1].isUppercase)
    }
}

extension Card: CustomStringConvertible {
    public var description: String { code() }
}

extension Card: Codable {
    public init(from decoder: Decoder) throws {
        let code = try decoder.singleValueContainer().decode(String.self)
        guard let card = Card.from(code: code) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Bad card code: \(code)")
            )
        }
        self = card
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(code())
    }
}

public extension Array where Element == Card {
    /// Build a pile from space-separated card codes, e.g. "KS QH js".
    static func pile(_ codes: String) -> [Card] {
        codes.split(whereSeparator: \.isWhitespace).compactMap { Card.from(code: String($0)) }
    }

    /// Space-separated codes, the inverse of `pile(_:)`.
    var codes: String { map { $0.code() }.joined(separator: " ") }
}
