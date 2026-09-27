import Foundation

/// Every player action that mutates the game. Moves are serializable so a
/// game in progress is persisted as (seed + move list) and replayed
/// deterministically on restore.
///
/// The JSON shape matches the Android app exactly, including the short
/// type tags. Android writes the discriminator key as `"t"` inside saved
/// games and as `"type"` inside exported backups (two differently
/// configured kotlinx-serialization instances), so decoding accepts both
/// and encoding picks one through `JSONEncoder.userInfo`.
public enum Move: Equatable, Hashable, Sendable {
    case draw
    case recycle
    case wasteToFoundation(foundation: Int)
    case wasteToTableau(column: Int)
    case tableauToFoundation(column: Int, foundation: Int)
    case foundationToTableau(foundation: Int, column: Int)
    case tableauToTableau(fromColumn: Int, cardIndex: Int, toColumn: Int)

    var tag: String {
        switch self {
        case .draw: return "draw"
        case .recycle: return "recycle"
        case .wasteToFoundation: return "wf"
        case .wasteToTableau: return "wt"
        case .tableauToFoundation: return "tf"
        case .foundationToTableau: return "ft"
        case .tableauToTableau: return "tt"
        }
    }
}

public extension CodingUserInfoKey {
    /// Selects the JSON key used for a move's type tag: `"t"` (default,
    /// matching Android's saved games) or `"type"` (backup exports).
    static let moveDiscriminator = CodingUserInfoKey(rawValue: "moveDiscriminator")!
}

extension Move: Codable {

    private struct AnyKey: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init?(intValue: Int) { return nil }
        init?(stringValue: String) { self.stringValue = stringValue }
        init(_ name: String) { stringValue = name }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: AnyKey.self)
        let tag = try container.decodeIfPresent(String.self, forKey: AnyKey("t"))
            ?? container.decodeIfPresent(String.self, forKey: AnyKey("type"))
        func int(_ name: String) throws -> Int {
            try container.decode(Int.self, forKey: AnyKey(name))
        }
        switch tag {
        case "draw": self = .draw
        case "recycle": self = .recycle
        case "wf": self = .wasteToFoundation(foundation: try int("foundation"))
        case "wt": self = .wasteToTableau(column: try int("column"))
        case "tf": self = .tableauToFoundation(column: try int("column"), foundation: try int("foundation"))
        case "ft": self = .foundationToTableau(foundation: try int("foundation"), column: try int("column"))
        case "tt": self = .tableauToTableau(
            fromColumn: try int("fromColumn"),
            cardIndex: try int("cardIndex"),
            toColumn: try int("toColumn")
        )
        default:
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown move type: \(tag ?? "none")")
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: AnyKey.self)
        let discriminator = (encoder.userInfo[.moveDiscriminator] as? String) ?? "t"
        try container.encode(tag, forKey: AnyKey(discriminator))
        switch self {
        case .draw, .recycle:
            break
        case let .wasteToFoundation(foundation):
            try container.encode(foundation, forKey: AnyKey("foundation"))
        case let .wasteToTableau(column):
            try container.encode(column, forKey: AnyKey("column"))
        case let .tableauToFoundation(column, foundation):
            try container.encode(column, forKey: AnyKey("column"))
            try container.encode(foundation, forKey: AnyKey("foundation"))
        case let .foundationToTableau(foundation, column):
            try container.encode(foundation, forKey: AnyKey("foundation"))
            try container.encode(column, forKey: AnyKey("column"))
        case let .tableauToTableau(fromColumn, cardIndex, toColumn):
            try container.encode(fromColumn, forKey: AnyKey("fromColumn"))
            try container.encode(cardIndex, forKey: AnyKey("cardIndex"))
            try container.encode(toColumn, forKey: AnyKey("toColumn"))
        }
    }
}

/// Result of successfully applying a `Move`.
public struct MoveResult: Equatable, Sendable {
    public let state: GameState
    /// Money delta: +5 onto a foundation, -5 off one, otherwise 0.
    public let scoreDelta: Int
    /// True when the move exposed (flipped) a face-down tableau card.
    public let flippedCard: Bool
    /// True when the game is won after this move.
    public let won: Bool
}
