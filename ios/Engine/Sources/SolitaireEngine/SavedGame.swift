import Foundation

/// Persistent form of a game in progress: the deal is identified by its
/// seed and the position by the move log, so the save stays tiny and
/// restoring is an exact deterministic replay (including undo history and
/// score). Wire-compatible with the Android app.
public struct SavedGame: Codable, Equatable, Sendable {
    public let seed: Int64
    public let drawMode: DrawMode
    public let moves: [Move]
    public let elapsedSeconds: Int64

    public init(seed: Int64, drawMode: DrawMode, moves: [Move], elapsedSeconds: Int64 = 0) {
        self.seed = seed
        self.drawMode = drawMode
        self.moves = moves
        self.elapsedSeconds = elapsedSeconds
    }

    private enum CodingKeys: String, CodingKey {
        case seed, drawMode, moves, elapsedSeconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        seed = try container.decode(Int64.self, forKey: .seed)
        drawMode = try container.decode(DrawMode.self, forKey: .drawMode)
        moves = try container.decode([Move].self, forKey: .moves)
        // Android omits this key when it is still zero.
        elapsedSeconds = try container.decodeIfPresent(Int64.self, forKey: .elapsedSeconds) ?? 0
    }
}

public enum SavedGameCodec {

    public static func encode(_ saved: SavedGame) -> String {
        let encoder = JSONEncoder()
        encoder.userInfo[.moveDiscriminator] = "t"
        guard let data = try? encoder.encode(saved),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// Returns nil instead of throwing on malformed/corrupt input.
    public static func decode(_ text: String) -> SavedGame? {
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(SavedGame.self, from: data)
    }
}
