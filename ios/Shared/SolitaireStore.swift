import Foundation
import SolitaireEngine

/// Persistence shared by the app and the widget extension.
///
/// Everything is stored as JSON strings whose codecs live (and are unit
/// tested) in the engine, in an App Group container so the widget plays
/// against the very same save the app uses. If the App Group is not
/// available - it needs a provisioning profile that includes it - the
/// store quietly falls back to the app's own defaults so the game still
/// works standalone.
public final class SolitaireStore {

    public static let appGroupId = "group.com.jackque.solitaire"

    private enum Keys {
        static let settings = "settings_json"
        static let statistics = "statistics_json"
        static let savedGame = "saved_game_json"
        static let widgetSelection = "widget_selection"
    }

    private let defaults: UserDefaults

    /// True when the App Group container is really in use, i.e. the app
    /// and the widget share one save.
    public let isShared: Bool

    public init() {
        if let shared = UserDefaults(suiteName: SolitaireStore.appGroupId) {
            defaults = shared
            isShared = true
        } else {
            defaults = .standard
            isShared = false
        }
    }

    // MARK: settings

    public func loadSettings() -> AppSettings {
        guard let text = defaults.string(forKey: Keys.settings) else {
            return AppSettingsCodec.decode("")
        }
        return AppSettingsCodec.decode(text)
    }

    public func save(settings: AppSettings) {
        defaults.set(AppSettingsCodec.encode(settings), forKey: Keys.settings)
    }

    // MARK: statistics

    public func loadStatistics() -> Statistics {
        guard let text = defaults.string(forKey: Keys.statistics) else { return Statistics() }
        return StatisticsCodec.decode(text) ?? Statistics()
    }

    public func save(statistics: Statistics) {
        defaults.set(StatisticsCodec.encode(statistics), forKey: Keys.statistics)
    }

    // MARK: game in progress

    public func loadSavedGame() -> SavedGame? {
        guard let text = defaults.string(forKey: Keys.savedGame) else { return nil }
        return SavedGameCodec.decode(text)
    }

    /// Passing nil clears the save (e.g. after a win).
    public func save(savedGame: SavedGame?) {
        if let savedGame {
            defaults.set(SavedGameCodec.encode(savedGame), forKey: Keys.savedGame)
        } else {
            defaults.removeObject(forKey: Keys.savedGame)
        }
    }

    // MARK: widget board selection

    /// The widget board's pending selection, encoded as "ZONE:index:card".
    public func loadWidgetSelection() -> Selection? {
        guard let text = defaults.string(forKey: Keys.widgetSelection) else { return nil }
        return SolitaireStore.decodeSelection(text)
    }

    public func save(widgetSelection: Selection?) {
        defaults.set(SolitaireStore.encodeSelection(widgetSelection), forKey: Keys.widgetSelection)
    }

    static func encodeSelection(_ selection: Selection?) -> String {
        guard let selection else { return "" }
        return "\(selection.zone.rawValue):\(selection.index):\(selection.cardIndex)"
    }

    static func decodeSelection(_ text: String) -> Selection? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let zone = Zone(rawValue: String(parts[0])),
              let index = Int(parts[1]),
              let cardIndex = Int(parts[2]) else { return nil }
        return Selection(zone: zone, index: index, cardIndex: cardIndex)
    }
}
