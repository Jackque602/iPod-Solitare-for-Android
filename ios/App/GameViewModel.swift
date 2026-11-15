import Foundation
import SwiftUI
import WidgetKit
import SolitaireEngine

/// Which modal screen is open, if any.
enum DialogState: Equatable {
    case menu
    case settings
    case stats
    case achievements
    case grandTour
    case controls
    case seedEntry
    case gameWon
    /// Asks before abandoning a deal in progress (it costs $52 and a loss).
    case confirmNewDeal(restart: Bool)
}

/// The app's single source of truth. Mirrors the Android `GameViewModel`:
/// it forwards intents to the engine session, persists after every move,
/// and republishes a snapshot the views render.
@MainActor
final class GameViewModel: ObservableObject {

    @Published private(set) var state: GameState
    @Published private(set) var bank: Int64 = 0
    @Published private(set) var stats = Statistics()
    @Published private(set) var elapsedSeconds: Int64 = 0
    @Published private(set) var canUndo = false
    @Published private(set) var autoCompleteAvailable = false
    @Published private(set) var won = false
    @Published var settings: AppSettings
    @Published var cursor = Cursor(zone: .stock)
    @Published var selection: Selection?
    @Published var dialog: DialogState?
    @Published var statusMessage: String?
    @Published private(set) var newAchievements: [AchievementId] = []

    private let store: SolitaireStore
    private let clock: () -> Int64
    private let seedSource: () -> Int64
    private var session: SolitaireSession
    private var timer: Timer?
    private var lastPersistedElapsed: Int64 = 0

    init(
        store: SolitaireStore = SolitaireStore(),
        clock: @escaping () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) },
        seedSource: @escaping () -> Int64 = { Int64.random(in: Int64.min...Int64.max) }
    ) {
        self.store = store
        self.clock = clock
        self.seedSource = seedSource

        let loadedSettings = store.loadSettings()
        let started = SolitaireSession.start(
            stats: store.loadStatistics(),
            savedGame: store.loadSavedGame(),
            newSeed: seedSource(),
            drawMode: loadedSettings.drawMode,
            timestampMillis: clock()
        )
        self.settings = loadedSettings
        self.session = started
        self.state = started.state

        persist()
        publish()
    }

    var timerLabel: String { timerText(elapsedSeconds, detail: settings.timerDetail) }

    // MARK: - Board interaction

    func onDirection(_ direction: Direction) {
        statusMessage = nil
        cursor = Navigator.move(state, cursor, direction)
    }

    func onConfirm() {
        apply(Navigator.activate(state, cursor, selection))
    }

    /// A tap moves the cursor there and activates, exactly like confirm.
    func onTap(_ target: Cursor) {
        cursor = Navigator.clamp(state, target)
        apply(Navigator.activate(state, cursor, selection))
    }

    /// Double tap / keyboard shortcut: send the top card to a foundation.
    func onSendToFoundation(_ target: Cursor? = nil) {
        let at = target.map { Navigator.clamp(state, $0) } ?? cursor
        cursor = at
        statusMessage = nil
        if TapPlay.sendToFoundation(session: session, cursor: at, timestampMillis: clock()) {
            afterMove(won: session.isWon)
        } else {
            statusMessage = "No foundation accepts that card"
        }
    }

    func onCancelSelection() {
        selection = nil
        statusMessage = nil
    }

    func onDraw() {
        let move: Move
        if !state.stock.isEmpty {
            move = .draw
        } else if !state.waste.isEmpty {
            move = .recycle
        } else {
            return
        }
        play(move)
    }

    func onUndo() {
        statusMessage = nil
        if session.undo() {
            selection = nil
            cursor = Navigator.clamp(session.state, cursor)
            persist()
            publish()
        } else {
            statusMessage = "Nothing to undo"
        }
    }

    func onHint() {
        if let hint = session.nextHint() {
            statusMessage = "Hint: " + MoveDescriber.describe(state, hint)
        } else {
            statusMessage = "No moves available - try Undo or a new game"
        }
    }

    func onAutoComplete() {
        guard session.isAutoCompleteAvailable else {
            statusMessage = "Auto-complete needs an empty stock and no hidden cards"
            return
        }
        session.autoCompleteAll(timestampMillis: clock())
        selection = nil
        cursor = Navigator.clamp(session.state, cursor)
        afterMove(won: session.isWon)
    }

    private func apply(_ activation: Activation) {
        if let move = activation.move {
            play(move)
        } else {
            selection = activation.selection
            statusMessage = nil
        }
    }

    private func play(_ move: Move) {
        statusMessage = nil
        guard let result = session.tryMove(move, timestampMillis: clock()) else {
            statusMessage = "Illegal move"
            return
        }
        selection = nil
        cursor = Navigator.clamp(session.state, cursor)
        afterMove(won: result.won)
    }

    private func afterMove(won: Bool) {
        if won {
            dialog = .gameWon
            newAchievements = session.consumeNewlyUnlocked()
        }
        persist()
        publish()
    }

    // MARK: - Game lifecycle

    /// New game / restart entry point; asks for confirmation mid-deal.
    func onNewGameRequested(restart: Bool = false) {
        if !session.isWon && state.moveCount > 0 {
            dialog = .confirmNewDeal(restart: restart)
        } else {
            startNewDeal(restart: restart)
        }
    }

    func onNewGameConfirmed(restart: Bool) {
        startNewDeal(restart: restart)
    }

    /// Deal a specific seed (from the seed-entry dialog).
    func onNewGame(seed: Int64) {
        session.newDeal(seed: seed, drawMode: settings.drawMode, timestampMillis: clock())
        afterNewDeal()
    }

    private func startNewDeal(restart: Bool) {
        if restart {
            session.restartDeal(timestampMillis: clock())
        } else {
            session.newDeal(seed: seedSource(), drawMode: settings.drawMode, timestampMillis: clock())
        }
        afterNewDeal()
    }

    private func afterNewDeal() {
        selection = nil
        cursor = Cursor(zone: .stock)
        dialog = nil
        newAchievements = []
        statusMessage = nil
        persist()
        publish()
    }

    // MARK: - Settings

    func update(_ transform: (inout AppSettings) -> Void) {
        var copy = settings
        transform(&copy)
        settings = copy
        store.save(settings: copy)
    }

    func onDrawModeChanged(_ mode: DrawMode) { update { $0.drawMode = mode } }
    func onSuitStyleChanged(_ style: SuitStyle) { update { $0.suitStyle = style } }
    func onTimerDetailChanged(_ detail: TimerDetail) { update { $0.timerDetail = detail } }
    func onReducedMotionChanged(_ enabled: Bool) { update { $0.eInkMode = enabled } }
    func onAppearanceChanged(_ appearance: Appearance) { update { $0.appearance = appearance } }
    func onMiniPlayerChanged(_ enabled: Bool) { update { $0.miniPlayer = enabled } }

    func toggleMiniPlayer() { onMiniPlayerChanged(!settings.miniPlayer) }

    // MARK: - Keyboard (iPad / Magic Keyboard)

    /// Handle a normalized key name; returns true when consumed.
    @discardableResult
    func onKey(_ keyName: String) -> Bool {
        guard dialog == nil, let action = settings.keyBindings.action(for: keyName) else { return false }
        switch action {
        case .left: onDirection(.left)
        case .right: onDirection(.right)
        case .up: onDirection(.up)
        case .down: onDirection(.down)
        case .confirm: onConfirm()
        case .cancel: onCancelSelection()
        case .draw: onDraw()
        case .toFoundation: onSendToFoundation()
        case .undo: onUndo()
        case .hint: onHint()
        case .autoComplete: onAutoComplete()
        case .newGame: onNewGameRequested(restart: false)
        case .restartDeal: onNewGameRequested(restart: true)
        case .menu: dialog = .menu
        case .stats: dialog = .stats
        case .fullRefresh: break // nothing to clear on a backlit screen
        }
        return true
    }

    // MARK: - Gameplay data export / import

    /// Everything worth carrying to another device: statistics (with the
    /// bank and achievements), settings, and the deal in progress with its
    /// move log. Byte-compatible with the Android app's export.
    func exportBackupJson() -> String {
        BackupCodec.encode(
            BackupData(
                statistics: session.stats,
                settings: settings,
                savedGame: session.isWon ? nil : session.toSavedGame()
            )
        )
    }

    /// Replace the app's data with an imported backup. Accepts both full
    /// backups and the older statistics-only format. No buy-in is charged
    /// for a restored in-progress deal.
    @discardableResult
    func importBackupJson(_ text: String) -> Bool {
        guard let backup = BackupCodec.decode(text) else { return false }
        if let imported = backup.settings {
            settings = imported
            store.save(settings: imported)
        }
        if let savedGame = backup.savedGame {
            session = SolitaireSession.start(
                stats: backup.statistics,
                savedGame: savedGame,
                newSeed: seedSource(),
                drawMode: settings.drawMode,
                timestampMillis: clock()
            )
        } else {
            session.importStatistics(backup.statistics)
        }
        selection = nil
        cursor = Cursor(zone: .stock)
        newAchievements = []
        statusMessage = nil
        persist()
        publish()
        return true
    }

    func notify(_ text: String) { statusMessage = text }

    // MARK: - Lifecycle & timer

    func onForeground() {
        reconcileWithStore()
        startTicker()
    }

    func onBackground() {
        timer?.invalidate()
        timer = nil
        persist()
    }

    /// The widget plays against the persisted save directly, so when the
    /// app returns to the foreground the in-memory session may be stale.
    /// If storage tells a different story, rebuild from it.
    private func reconcileWithStore() {
        let storedStats = store.loadStatistics()
        let storedSave = store.loadSavedGame()
        let inMemory = session.isWon ? nil : session.toSavedGame()
        let sameGame = storedSave?.moves == inMemory?.moves && storedSave?.seed == inMemory?.seed
        guard !sameGame || storedStats != session.stats else { return }

        session = SolitaireSession.start(
            stats: storedStats,
            savedGame: storedSave,
            newSeed: seedSource(),
            drawMode: settings.drawMode,
            timestampMillis: clock()
        )
        selection = nil
        cursor = Cursor(zone: .stock)
        newAchievements = []
        statusMessage = nil
        publish()
    }

    private func startTicker() {
        timer?.invalidate()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        guard !session.isWon, dialog == nil else { return }
        session.tick()
        elapsedSeconds = session.elapsedSeconds
        // Persist the timer occasionally so a force-quit loses at most half
        // a minute of it (moves persist instantly).
        if session.elapsedSeconds - lastPersistedElapsed >= 30 { persist() }
    }

    // MARK: - Internals

    private func persist() {
        lastPersistedElapsed = session.elapsedSeconds
        store.save(savedGame: session.isWon ? nil : session.toSavedGame())
        store.save(statistics: session.stats)
        store.save(widgetSelection: nil)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func publish() {
        state = session.state
        bank = session.bank
        stats = session.stats
        elapsedSeconds = session.elapsedSeconds
        canUndo = session.canUndo
        autoCompleteAvailable = session.isAutoCompleteAvailable
        won = session.isWon
    }
}
