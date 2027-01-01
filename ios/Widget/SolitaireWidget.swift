import SwiftUI
import WidgetKit
import SolitaireEngine

struct SolitaireEntry: TimelineEntry {
    let date: Date
    let state: GameState?
    let bank: Int64
    let selection: Selection?
    let autoCompleteAvailable: Bool
    let suitStyle: SuitStyle
}

struct SolitaireProvider: TimelineProvider {

    func placeholder(in context: Context) -> SolitaireEntry {
        SolitaireEntry(
            date: Date(),
            state: Dealer.deal(seed: 1, drawMode: .drawThree),
            bank: -52,
            selection: nil,
            autoCompleteAvailable: false,
            suitStyle: .inverted
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SolitaireEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SolitaireEntry>) -> Void) {
        // The board only changes when someone plays, and every action
        // reloads the timeline itself, so a single never-expiring entry is
        // all that is needed.
        completion(Timeline(entries: [currentEntry()], policy: .never))
    }

    private func currentEntry() -> SolitaireEntry {
        let store = SolitaireStore()
        let stats = store.loadStatistics()
        let game = store.loadSavedGame().flatMap { KlondikeGame.restore($0) }
        let state = game?.state
        return SolitaireEntry(
            date: Date(),
            state: state,
            bank: stats.bank,
            selection: state.flatMap { Navigator.sanitize($0, store.loadWidgetSelection()) },
            autoCompleteAvailable: state.map { Klondike.isAutoCompleteAvailable($0) } ?? false,
            // The board honours the card design chosen in the app.
            suitStyle: store.loadSettings().suitStyle
        )
    }
}

/// A tap-playable Solitaire board on the home screen. Every pile is its
/// own tap target wired to `BoardTapIntent`, so a whole game can be
/// played without opening the app; the app shares the same save.
struct SolitaireWidgetView: View {
    @Environment(\.colorScheme) private var scheme

    let entry: SolitaireEntry

    private var palette: BoardPalette { .of(scheme, style: entry.suitStyle) }

    var body: some View {
        GeometryReader { geometry in
            let gap: CGFloat = 3
            let cardWidth = min(
                (geometry.size.width - gap * 6) / 7,
                geometry.size.height * 0.26 / CardMetrics.aspect
            )
            VStack(spacing: 4) {
                header
                if let state = entry.state {
                    topRow(state: state, cardWidth: cardWidth, gap: gap)
                    tableau(
                        state: state,
                        cardWidth: cardWidth,
                        gap: gap,
                        available: geometry.size.height
                            - cardWidth * CardMetrics.aspect
                            - 44
                    )
                } else {
                    Spacer()
                    Text("Ready for a new deal")
                        .font(.system(size: 13))
                    Text("New deals cost $52")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.ink.opacity(0.7))
                    Spacer()
                }
            }
        }
        .foregroundStyle(palette.ink)
        .containerBackground(palette.surface, for: .widget)
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text(statusText)
                .font(.system(size: 13, weight: .bold))
                .lineLimit(1)
            Spacer(minLength: 0)
            Button(intent: BoardTapIntent(token: WidgetGame.undoToken)) {
                Text("Undo").font(.system(size: 11))
            }
            .buttonStyle(WidgetChipStyle(ink: palette.ink))
            if entry.autoCompleteAvailable {
                Button(intent: BoardTapIntent(token: WidgetGame.autoToken)) {
                    Text("Auto").font(.system(size: 11))
                }
                .buttonStyle(WidgetChipStyle(ink: palette.ink))
            }
            Button(intent: BoardTapIntent(token: WidgetGame.newToken)) {
                Text("New").font(.system(size: 11))
            }
            .buttonStyle(WidgetChipStyle(ink: palette.ink))
        }
    }

    private var statusText: String {
        guard let state = entry.state else { return moneyText(entry.bank) }
        return "\(moneyText(entry.bank)) · \(state.moveCount) moves"
    }

    private func topRow(state: GameState, cardWidth: CGFloat, gap: CGFloat) -> some View {
        HStack(spacing: gap) {
            ForEach(0..<4, id: \.self) { foundation in
                pileButton(token: "f\(foundation)") {
                    Group {
                        if let top = state.foundations[foundation].last {
                            CardFace(card: top, width: cardWidth, style: entry.suitStyle)
                        } else {
                            EmptySlot(width: cardWidth, style: entry.suitStyle, label: "A")
                        }
                    }
                    .selectionHighlight(
                        entry.selection?.zone == .foundation && entry.selection?.index == foundation,
                        width: cardWidth,
                        style: entry.suitStyle
                    )
                }
            }
            Spacer(minLength: 0).frame(width: cardWidth)
            pileButton(token: "stock") {
                Group {
                    if state.stock.isEmpty {
                        EmptySlot(width: cardWidth, style: entry.suitStyle, label: state.waste.isEmpty ? "" : "R")
                    } else {
                        CardBack(width: cardWidth, style: entry.suitStyle, badge: "\(state.stock.count)")
                    }
                }
            }
            pileButton(token: "waste") {
                Group {
                    if let top = state.waste.last {
                        CardFace(card: top, width: cardWidth, style: entry.suitStyle)
                    } else {
                        EmptySlot(width: cardWidth, style: entry.suitStyle)
                    }
                }
                .selectionHighlight(entry.selection?.zone == .waste, width: cardWidth, style: entry.suitStyle)
            }
        }
    }

    private func tableau(
        state: GameState, cardWidth: CGFloat, gap: CGFloat, available: CGFloat
    ) -> some View {
        HStack(alignment: .top, spacing: gap) {
            ForEach(0..<7, id: \.self) { column in
                pileButton(token: "t\(column)") {
                    columnView(
                        cards: state.tableau[column],
                        column: column,
                        cardWidth: cardWidth,
                        available: max(available, cardWidth * CardMetrics.aspect)
                    )
                }
            }
        }
    }

    private func columnView(
        cards: [Card], column: Int, cardWidth: CGFloat, available: CGFloat
    ) -> some View {
        let cardHeight = cardWidth * CardMetrics.aspect
        let downCount = cards.filter { !$0.faceUp }.count
        let upCount = cards.count - downCount
        var downStep = cardHeight * 0.16
        var upStep = cardHeight * 0.30
        let needed = cardHeight + downStep * CGFloat(downCount) + upStep * CGFloat(max(upCount - 1, 0))
        if needed > available && cards.count > 1 {
            let scale = (available - cardHeight) / (needed - cardHeight)
            downStep *= scale
            upStep *= scale
        }
        var offsets: [CGFloat] = []
        var y: CGFloat = 0
        for card in cards {
            offsets.append(y)
            y += card.faceUp ? upStep : downStep
        }
        let selectedFrom = (entry.selection?.zone == .tableau && entry.selection?.index == column)
            ? entry.selection?.cardIndex
            : nil

        return ZStack(alignment: .top) {
            if cards.isEmpty {
                EmptySlot(width: cardWidth, style: entry.suitStyle)
                    .selectionHighlight(selectedFrom != nil, width: cardWidth, style: entry.suitStyle)
            } else {
                ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                    Group {
                        if card.faceUp {
                            CardFace(card: card, width: cardWidth, style: entry.suitStyle)
                        } else {
                            CardBack(width: cardWidth, style: entry.suitStyle)
                        }
                    }
                    .selectionHighlight(
                        selectedFrom.map { index >= $0 } ?? false,
                        width: cardWidth,
                        style: entry.suitStyle
                    )
                    .offset(y: offsets[index])
                }
            }
        }
        .frame(width: cardWidth, height: available, alignment: .top)
    }

    private func pileButton<Content: View>(
        token: String, @ViewBuilder content: () -> Content
    ) -> some View {
        Button(intent: BoardTapIntent(token: token)) {
            content()
        }
        .buttonStyle(.plain)
    }
}

private struct WidgetChipStyle: ButtonStyle {
    var ink: Color = .black

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ink)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(ink, lineWidth: 1))
    }
}

struct SolitaireWidget: Widget {
    let kind = "SolitaireBoardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SolitaireProvider()) { entry in
            SolitaireWidgetView(entry: entry)
        }
        .configurationDisplayName("Solitaire")
        .description("A tap-playable Solitaire board. Tap a pile to pick it up, then tap where it goes.")
        .supportedFamilies([.systemLarge, .systemExtraLarge])
        .contentMarginsDisabled()
    }
}

@main
struct SolitaireWidgetBundle: WidgetBundle {
    var body: some Widget {
        SolitaireWidget()
    }
}
