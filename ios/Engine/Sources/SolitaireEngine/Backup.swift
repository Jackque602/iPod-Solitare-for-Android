import Foundation

/// Complete portable snapshot of the app's data: statistics (including
/// the cumulative bank and achievements), settings, and the deal in
/// progress with its move log - so an import restores the exact position,
/// undo history and score.
///
/// The JSON shape is the Android app's gameplay-data export, so backups
/// move between an iPhone and an Android phone in either direction. It is
/// also a superset of the older statistics-only export
/// (`{"version":1,"statistics":{...}}`), which still imports here.
public struct BackupData: Codable, Sendable {
    public var version: Int
    public var statistics: Statistics
    public var settings: AppSettings?
    public var savedGame: SavedGame?

    public init(
        version: Int = 2,
        statistics: Statistics,
        settings: AppSettings? = nil,
        savedGame: SavedGame? = nil
    ) {
        self.version = version
        self.statistics = statistics
        self.settings = settings
        self.savedGame = savedGame
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 2
        statistics = try c.decode(Statistics.self, forKey: .statistics)
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings)
        savedGame = try c.decodeIfPresent(SavedGame.self, forKey: .savedGame)
    }
}

public enum BackupCodec {

    /// Android writes backups with `"type"` as the move discriminator
    /// (its backup serializer uses the kotlinx default), so exports from
    /// here match byte-for-byte in shape.
    public static func encode(_ backup: BackupData) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.userInfo[.moveDiscriminator] = "type"
        guard let data = try? encoder.encode(backup),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// Returns nil instead of throwing on malformed input. Embedded
    /// settings pass through the normal settings migrations so backups
    /// from older app versions land on current defaults correctly.
    public static func decode(_ text: String) -> BackupData? {
        guard let data = text.data(using: .utf8),
              var backup = try? JSONDecoder().decode(BackupData.self, from: data) else { return nil }
        backup.settings = backup.settings.map { AppSettingsCodec.migrate($0) }
        return backup
    }
}
