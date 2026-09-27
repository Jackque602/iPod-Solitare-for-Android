import AppIntents
import Foundation
import WidgetKit
import SolitaireEngine

/// Tapping a pile in the widget runs one of these. Interactive widgets
/// (iOS 17+) execute the intent in the widget extension's process, so the
/// move is applied to the shared save and the timeline reloads - the
/// board is genuinely playable without opening the app.
struct BoardTapIntent: AppIntent {
    static var title: LocalizedStringResource = "Play a Solitaire move"
    static var isDiscoverable = false

    /// Pile token: "stock", "waste", "f0".."f3", "t0".."t6", or one of the
    /// control tokens "undo", "auto", "new".
    @Parameter(title: "Target")
    var token: String

    init() { token = "" }

    init(token: String) { self.token = token }

    func perform() async throws -> some IntentResult {
        WidgetGame.handle(token: token)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Executes widget actions against the same persisted game the app uses:
/// load, apply, save. The app reconciles from storage when it returns to
/// the foreground, so play flows freely between widget and app.
enum WidgetGame {

    static let undoToken = "undo"
    static let autoToken = "auto"
    static let newToken = "new"

    static func cursor(for token: String) -> Cursor? {
        switch token {
        case "stock": return Cursor(zone: .stock)
        case "waste": return Cursor(zone: .waste)
        default:
            guard let kind = token.first, let index = Int(token.dropFirst()) else { return nil }
            switch kind {
            case "f": return (0...3).contains(index) ? Cursor(zone: .foundation, index: index) : nil
            case "t": return (0...6).contains(index) ? Cursor(zone: .tableau, index: index) : nil
            default: return nil
            }
        }
    }

    static func handle(token: String) {
        let store = SolitaireStore()
        let stats = store.loadStatistics()
        let saved = store.loadSavedGame()
        let settings = store.loadSettings()
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let seed = Int64.random(in: Int64.min...Int64.max)

        switch token {
        case newToken:
            let session = SolitaireSession.start(
                stats: stats, savedGame: saved, newSeed: seed,
                drawMode: settings.drawMode, timestampMillis: now
            )
            // `start` already deals fresh (charging the buy-in) when there
            // was no usable save; only a genuinely restored deal needs a
            // new one, which records its loss and charges again.
            let restoredExisting = saved.map {
                session.state.seed == $0.seed && session.state.moveCount == $0.moves.count
            } ?? false
            if restoredExisting && !session.isWon {
                session.newDeal(seed: seed, drawMode: settings.drawMode, timestampMillis: now)
            }
            store.save(widgetSelection: nil)
            persist(session, to: store)

        case undoToken:
            guard let saved else { return }
            let session = SolitaireSession.start(
                stats: stats, savedGame: saved, newSeed: seed,
                drawMode: settings.drawMode, timestampMillis: now
            )
            if session.undo() {
                store.save(widgetSelection: nil)
                persist(session, to: store)
            }

        case autoToken:
            guard let saved else { return }
            let session = SolitaireSession.start(
                stats: stats, savedGame: saved, newSeed: seed,
                drawMode: settings.drawMode, timestampMillis: now
            )
            guard session.isAutoCompleteAvailable else { return }
            session.autoCompleteAll(timestampMillis: now)
            store.save(widgetSelection: nil)
            persist(session, to: store)

        default:
            guard let saved, let cursor = cursor(for: token) else { return }
            let session = SolitaireSession.start(
                stats: stats, savedGame: saved, newSeed: seed,
                drawMode: settings.drawMode, timestampMillis: now
            )
            let previous = Navigator.sanitize(session.state, store.loadWidgetSelection())
            let next = TapPlay.tap(
                session: session,
                selection: previous,
                cursor: cursor,
                deepenOnRepeat: true,
                timestampMillis: now
            )
            store.save(widgetSelection: next)
            persist(session, to: store)
        }
    }

    private static func persist(_ session: SolitaireSession, to store: SolitaireStore) {
        store.save(savedGame: session.isWon ? nil : session.toSavedGame())
        store.save(statistics: session.stats)
    }
}
