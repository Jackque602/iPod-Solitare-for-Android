import SwiftUI
import UniformTypeIdentifiers
import SolitaireEngine

/// Every modal screen, presented as a sheet from the game board.
struct DialogHost: ViewModifier {
    @ObservedObject var viewModel: GameViewModel

    func body(content: Content) -> some View {
        content.sheet(
            isPresented: Binding(
                get: { viewModel.dialog != nil },
                set: { if !$0 { viewModel.dialog = nil } }
            )
        ) {
            NavigationStack {
                Group {
                    switch viewModel.dialog {
                    case .menu: MenuDialog(viewModel: viewModel)
                    case .settings: SettingsDialog(viewModel: viewModel)
                    case .stats: StatsDialog(viewModel: viewModel)
                    case .achievements: AchievementsDialog(viewModel: viewModel)
                    case .grandTour: GrandTourDialog(viewModel: viewModel)
                    case .controls: ControlsDialog(viewModel: viewModel)
                    case .seedEntry: SeedDialog(viewModel: viewModel)
                    case .gameWon: WonDialog(viewModel: viewModel)
                    case let .confirmNewDeal(restart): ConfirmDialog(viewModel: viewModel, restart: restart)
                    case nil: EmptyView()
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Close") { viewModel.dialog = nil }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .tint(.primary)
        }
    }
}

extension View {
    func dialogHost(_ viewModel: GameViewModel) -> some View {
        modifier(DialogHost(viewModel: viewModel))
    }
}

// MARK: - Menu

private struct MenuDialog: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        List {
            Section {
                Button("Resume") { viewModel.dialog = nil }
                Button("New Game") { viewModel.onNewGameRequested(restart: false) }
                Button("Restart This Deal") { viewModel.onNewGameRequested(restart: true) }
                Button("New Game From Seed…") { viewModel.dialog = .seedEntry }
            }
            Section {
                Button("Hint") {
                    viewModel.dialog = nil
                    viewModel.onHint()
                }
                Button("Auto-Complete") {
                    viewModel.dialog = nil
                    viewModel.onAutoComplete()
                }
                .disabled(!viewModel.autoCompleteAvailable)
            }
            Section {
                Button("Statistics") { viewModel.dialog = .stats }
                Button("Achievements") { viewModel.dialog = .achievements }
                Button("Settings") { viewModel.dialog = .settings }
                Button("Controls") { viewModel.dialog = .controls }
            }
        }
        .navigationTitle("Solitaire")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Settings

private struct SettingsDialog: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        List {
            Section("Appearance") {
                Picker("Theme", selection: Binding(
                    get: { viewModel.settings.appearance },
                    set: { viewModel.onAppearanceChanged($0) }
                )) {
                    ForEach(Appearance.allCases, id: \.self) { appearance in
                        Text(appearance.label).tag(appearance)
                    }
                }
                Toggle("Mini player", isOn: Binding(
                    get: { viewModel.settings.miniPlayer },
                    set: { viewModel.onMiniPlayerChanged($0) }
                ))
                Text("Mini player keeps the game in the bottom half of the screen "
                     + "for one-handed play. Tap the strip above it to go back to full screen.")
                    .font(.footnote)
            }
            Section("Cards") {
                Picker("Red suits", selection: Binding(
                    get: { viewModel.settings.suitStyle },
                    set: { viewModel.onSuitStyleChanged($0) }
                )) {
                    ForEach(SuitStyle.allCases, id: \.self) { style in
                        Text(style.label).tag(style)
                    }
                }
                HStack {
                    Text("Preview")
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(Suit.allCases, id: \.self) { suit in
                            CardFace(
                                card: Card(rank: .king, suit: suit, faceUp: true),
                                width: 34,
                                style: viewModel.settings.suitStyle
                            )
                        }
                    }
                }
            }
            Section("Game") {
                Picker("Draw mode (next deal)", selection: Binding(
                    get: { viewModel.settings.drawMode },
                    set: { viewModel.onDrawModeChanged($0) }
                )) {
                    Text("Draw 1").tag(DrawMode.drawOne)
                    Text("Draw 3").tag(DrawMode.drawThree)
                }
                Picker("Timer", selection: Binding(
                    get: { viewModel.settings.timerDetail },
                    set: { viewModel.onTimerDetailChanged($0) }
                )) {
                    ForEach(TimerDetail.allCases, id: \.self) { detail in
                        Text(detail.label).tag(detail)
                    }
                }
                Toggle("Reduced motion", isOn: Binding(
                    get: { viewModel.settings.eInkMode },
                    set: { viewModel.onReducedMotionChanged($0) }
                ))
            }
            Section {
                Text("The draw mode applies from your next deal; the deal in progress keeps the mode it was dealt with.")
                    .font(.footnote)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Statistics

private struct StatsDialog: View {
    @ObservedObject var viewModel: GameViewModel
    @State private var exporting = false
    @State private var importing = false

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter
    }()

    var body: some View {
        let stats = viewModel.stats
        List {
            Section("Score") {
                row("Cumulative score", moneyText(stats.bank))
                row("Highest score", moneyText(stats.highestBank))
                row("Lowest score", moneyText(stats.lowestBank))
            }
            Section("Record") {
                row("Deals started", "\(stats.gamesStarted)")
                row("Wins", "\(stats.wins)")
                row("Losses", "\(stats.losses)")
                if stats.gamesCompleted > 0 {
                    row("Win rate", "\(stats.wins * 100 / stats.gamesCompleted)%")
                }
                row("Current win streak", "\(stats.currentWinStreak)")
                row("Best win streak", "\(stats.bestWinStreak)")
                row("Worst loss streak", "\(stats.worstLossStreak)")
            }
            Section("Play") {
                row("Total moves", "\(stats.totalMoves)")
                row("Total time", durationText(stats.totalTimeSeconds))
                row("Foundation cards", "\(stats.totalFoundationCards)")
                row("Best game score", stats.bestGameScore.map(signedMoneyText) ?? "—")
                row("Worst game score", stats.worstGameScore.map(signedMoneyText) ?? "—")
                row(
                    "Average game score",
                    stats.averageGameScore.map { String(format: "%.1f", $0) } ?? "—"
                )
            }
            let fastest = stats.fastestWins()
            let fewestMoves = stats.fewestMoveWins()
            if !fastest.isEmpty {
                Section("Fastest wins") {
                    ForEach(Array(fastest.enumerated()), id: \.offset) { index, game in
                        leaderboardRow(
                            rank: index + 1,
                            value: durationText(game.durationSeconds),
                            detail: "\(game.moves) moves",
                            game: game
                        )
                    }
                }
            }
            if !fewestMoves.isEmpty {
                Section("Fewest moves to win") {
                    ForEach(Array(fewestMoves.enumerated()), id: \.offset) { index, game in
                        leaderboardRow(
                            rank: index + 1,
                            value: "\(game.moves) moves",
                            detail: durationText(game.durationSeconds),
                            game: game
                        )
                    }
                }
                Section {
                    Text("Both boards cover the \(Statistics.historyLimit) most recent "
                         + "completed games your history keeps.")
                        .font(.footnote)
                }
            }
            if !stats.history.isEmpty {
                Section("Recent games") {
                    ForEach(Array(stats.history.prefix(10).enumerated()), id: \.offset) { _, game in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.won ? "Won  \(signedMoneyText(game.gameScore))"
                                          : "Lost  \(signedMoneyText(game.gameScore))")
                                .font(.system(size: 14, weight: .medium))
                            Text("\(game.moves) moves · \(durationText(game.durationSeconds)) · "
                                 + Self.dateFormatter.string(
                                     from: Date(timeIntervalSince1970: Double(game.timestampMillis) / 1000)
                                   ))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section("Gameplay data") {
                Button("Export Gameplay Data…") { exporting = true }
                Button("Import Gameplay Data…") { importing = true }
                Text("One file holds your statistics, settings, achievements and the deal in progress. "
                     + "It is the same format the Android app uses, so a backup moves between phones.")
                    .font(.footnote)
            }
        }
        .navigationTitle("Statistics")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(
            isPresented: $exporting,
            document: BackupDocument(text: viewModel.exportBackupJson()),
            contentType: .json,
            defaultFilename: "solitaire-backup"
        ) { result in
            viewModel.notify(
                (try? result.get()) != nil ? "Gameplay data exported" : "Export failed"
            )
        }
        .fileImporter(
            isPresented: $importing,
            allowedContentTypes: [.json, .plainText, .data]
        ) { result in
            switch result {
            case let .success(url):
                let needsScope = url.startAccessingSecurityScopedResource()
                defer { if needsScope { url.stopAccessingSecurityScopedResource() } }
                guard let text = try? String(contentsOf: url, encoding: .utf8),
                      viewModel.importBackupJson(text) else {
                    viewModel.notify("Import failed: not a valid backup file")
                    return
                }
                viewModel.notify("Gameplay data imported")
                viewModel.dialog = nil
            case .failure:
                viewModel.notify("Import failed")
            }
        }
    }

    private func leaderboardRow(
        rank: Int, value: String, detail: String, game: CompletedGame
    ) -> some View {
        HStack(spacing: 10) {
            Text("\(rank)")
                .font(.system(size: 13, weight: .bold))
                .frame(width: 16, alignment: .leading)
                .foregroundStyle(.secondary)
            Text(value).font(.system(size: 15, weight: .medium))
            Spacer()
            Text(detail + "  ·  " + Self.dateFormatter.string(
                from: Date(timeIntervalSince1970: Double(game.timestampMillis) / 1000)
            ))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value).fontWeight(.medium)
        }
        .font(.system(size: 15))
    }
}

/// Minimal document wrapper so the backup can be written with the
/// standard Files exporter.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        let data = configuration.file.regularFileContents ?? Data()
        text = String(data: data, encoding: .utf8) ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

// MARK: - Achievements

private struct AchievementsDialog: View {
    @ObservedObject var viewModel: GameViewModel

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    var body: some View {
        let achievements = viewModel.stats.achievements
        List {
            ForEach(AchievementId.allCases, id: \.self) { id in
                let unlockedAt = achievements.unlockedAt(id)
                let isGrandTour = id == .aceGrandTour
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(id.title).font(.system(size: 15, weight: .bold))
                        Spacer()
                        Text(status(id: id, unlockedAt: unlockedAt, achievements: achievements))
                            .font(.system(size: 13, weight: unlockedAt != nil ? .bold : .regular))
                    }
                    Text(id.details).font(.system(size: 12)).foregroundStyle(.secondary)
                    if isGrandTour {
                        Text("Tap to see all 24 arrangements")
                            .font(.system(size: 11, weight: .medium))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if isGrandTour { viewModel.dialog = .grandTour }
                }
            }
        }
        .navigationTitle("Achievements")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func status(id: AchievementId, unlockedAt: Int64?, achievements: AchievementsState) -> String {
        if let unlockedAt {
            return "★ " + Self.dateFormatter.string(
                from: Date(timeIntervalSince1970: Double(unlockedAt) / 1000)
            )
        }
        if id == .aceGrandTour {
            return "\(achievements.aceConfigurationsSeen.count) / \(AchievementsState.aceConfigurationTotal)"
        }
        return "Not yet"
    }
}

/// The Grand Tour progress board: all 24 foundation arrangements, solid
/// with a check when collected, dashed while still needed.
private struct GrandTourDialog: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        let seen = viewModel.stats.achievements.aceConfigurationsSeen
        let all = Achievements.allFoundationConfigurations()
        List {
            Section {
                Text("\(seen.count) / \(AchievementsState.aceConfigurationTotal) arrangements collected")
                    .font(.system(size: 15, weight: .bold))
                Text("Each tile is a final foundation order, left to right. Solid tiles with a check "
                     + "are collected; dashed tiles are still needed.")
                    .font(.footnote)
            }
            ForEach(Array(stride(from: 0, to: all.count, by: 6)), id: \.self) { start in
                let group = Array(all[start..<min(start + 6, all.count)])
                Section {
                    ForEach(Array(stride(from: 0, to: group.count, by: 3)), id: \.self) { rowStart in
                        HStack(spacing: 6) {
                            ForEach(Array(group[rowStart..<min(rowStart + 3, group.count)]), id: \.self) { code in
                                ConfigurationTile(code: code, done: seen.contains(code))
                            }
                        }
                    }
                } header: {
                    HStack(spacing: 4) {
                        Text("Aces led by")
                        if let suit = Suit.from(letter: group[0].first!) {
                            SuitGlyph(suit: suit, style: viewModel.settings.suitStyle, size: 13)
                        }
                    }
                }
            }
        }
        .navigationTitle("Grand Tour")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ConfigurationTile: View {
    let code: String
    let done: Bool

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(code.enumerated()), id: \.offset) { _, letter in
                if let suit = Suit.from(letter: letter) {
                    SuitGlyph(suit: suit, style: .inverted, size: 12)
                }
            }
            Text(done ? "✓" : " ")
                .font(.system(size: 11, weight: .bold))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .overlay(
            Rectangle().stroke(
                .black,
                style: done
                    ? StrokeStyle(lineWidth: 2)
                    : StrokeStyle(lineWidth: 1, dash: [3, 3])
            )
        )
    }
}

// MARK: - Controls

private struct ControlsDialog: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        List {
            Section("Touch") {
                Text("Tap a card to pick it up, then tap where it should go. "
                     + "Tap a buried face-up card to take the whole run from there. "
                     + "Double-tap sends a card straight to a foundation. "
                     + "Shake the phone to undo.")
                    .font(.system(size: 13))
            }
            Section("Keyboard (iPad / Magic Keyboard)") {
                ForEach(KeyAction.allCases, id: \.self) { action in
                    HStack {
                        Text(action.label)
                        Spacer()
                        Text(viewModel.settings.keyBindings.keys(for: action)
                            .joined(separator: " / "))
                            .foregroundStyle(.secondary)
                    }
                    .font(.system(size: 13))
                }
            }
        }
        .navigationTitle("Controls")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Seed, win and confirmation

private struct SeedDialog: View {
    @ObservedObject var viewModel: GameViewModel
    @State private var text = ""
    @State private var error = false

    var body: some View {
        List {
            Section {
                Text("Current deal seed: \(viewModel.state.seed)")
                Text("The same seed always deals the same game - on iOS and Android alike. "
                     + "Starting a new deal costs $52.")
                    .font(.footnote)
            }
            Section {
                TextField("Seed", text: $text)
                    .keyboardType(.numbersAndPunctuation)
                    .autocorrectionDisabled()
                if error {
                    Text("Enter a whole number").font(.footnote).foregroundStyle(.red)
                }
                Button("Deal") {
                    if let seed = Int64(text.trimmingCharacters(in: .whitespaces)) {
                        viewModel.onNewGame(seed: seed)
                    } else {
                        error = true
                    }
                }
            }
        }
        .navigationTitle("New Game From Seed")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WonDialog: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        List {
            Section {
                Text("You won!").font(.title2.bold())
                Text("This deal: +$\(Scoring.winNet)")
                Text("Cumulative score: \(moneyText(viewModel.bank))")
                Text("Moves: \(viewModel.state.moveCount)   Time: \(durationText(viewModel.elapsedSeconds))")
            }
            Section("Your record") {
                let stats = viewModel.stats
                HStack {
                    Text("Games played")
                    Spacer()
                    Text("\(stats.gamesStarted)").fontWeight(.medium)
                }
                HStack {
                    Text("Games won")
                    Spacer()
                    Text("\(stats.wins)").fontWeight(.medium)
                }
                if stats.gamesCompleted > 0 {
                    HStack {
                        Text("Win rate")
                        Spacer()
                        Text("\(stats.wins * 100 / stats.gamesCompleted)%").fontWeight(.medium)
                    }
                }
            }
            if !viewModel.newAchievements.isEmpty {
                Section("Achievement unlocked") {
                    ForEach(viewModel.newAchievements, id: \.self) { id in
                        Text("★ \(id.title)").fontWeight(.medium)
                    }
                    Button("View Achievements") { viewModel.dialog = .achievements }
                }
            }
            Section {
                Button("New Game") { viewModel.onNewGameConfirmed(restart: false) }
                Button("View Board") { viewModel.dialog = nil }
            }
        }
        .navigationTitle("Game Won")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ConfirmDialog: View {
    @ObservedObject var viewModel: GameViewModel
    let restart: Bool

    var body: some View {
        List {
            Section {
                Text(restart ? "Restart this deal?" : "Start a new game?")
                    .font(.headline)
                Text("The current deal counts as a loss and the next deal costs $52.")
                    .font(.footnote)
            }
            Section {
                Button("Deal") { viewModel.onNewGameConfirmed(restart: restart) }
                Button("Cancel") { viewModel.dialog = nil }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
