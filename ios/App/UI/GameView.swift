import Combine
import SwiftUI
import SolitaireEngine

/// Screen shapes the board adapts to, mirroring the Android build:
/// - `tall`: classic portrait phone layout (status bar / board / buttons)
/// - `compact`: near-square, landscape or wide screens, with the action
///   buttons in a vertical rail so the tableau keeps its height.
enum LayoutMode {
    case tall
    case compact
}

/// Pure sizing policy so it is testable and matches the Android rule.
func layoutModeFor(width: CGFloat, height: CGFloat) -> LayoutMode {
    height >= width * 1.15 ? .tall : .compact
}

struct GameView: View {
    @ObservedObject var viewModel: GameViewModel
    @Environment(\.colorScheme) private var scheme

    private var palette: BoardPalette { .of(scheme, style: viewModel.settings.suitStyle) }

    /// How much of the screen the board keeps in mini-player mode.
    private static let miniPlayerFraction: CGFloat = 0.5

    var body: some View {
        GeometryReader { geometry in
            let mini = viewModel.settings.miniPlayer
            let boardHeight = mini
                ? geometry.size.height * Self.miniPlayerFraction
                : geometry.size.height
            // Halving the height makes the play area short and wide, so the
            // same rule that handles landscape picks the compact layout
            // (slim status line, buttons in a side rail) on its own.
            let mode = layoutModeFor(width: geometry.size.width, height: boardHeight)

            VStack(spacing: 0) {
                if mini {
                    miniPlayerShade(height: geometry.size.height - boardHeight)
                }
                Group {
                    switch mode {
                    case .tall: tallLayout
                    case .compact: compactLayout
                    }
                }
                .frame(height: boardHeight)
                .background(palette.surface)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .background(palette.surface)
        }
        // iPad / Magic Keyboard support reuses the shared key bindings.
        .focusable()
        .onKeyPress { press in
            viewModel.onKey(keyName(for: press)) ? .handled : .ignored
        }
        // Shake to undo, the iOS idiom for the Android back-button undo.
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in
            if viewModel.selection != nil {
                viewModel.onCancelSelection()
            } else {
                viewModel.onUndo()
            }
        }
    }

    // MARK: mini player

    /// The empty strip above the board in mini-player mode. iOS will not
    /// let an iPhone app resize its own window, so the game reserves the
    /// top of the screen instead and plays in the half still in reach.
    /// Tapping it (or the grabber) goes back to full screen.
    private func miniPlayerShade(height: CGFloat) -> some View {
        VStack {
            Spacer(minLength: 0)
            Capsule()
                .fill(palette.ink.opacity(0.45))
                .frame(width: 44, height: 5)
            Text("Tap to expand")
                .font(.system(size: 12))
                .foregroundStyle(palette.ink.opacity(0.7))
                .padding(.top, 4)
                .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity)
        .frame(height: max(height, 0))
        .background(palette.surface)
        .contentShape(Rectangle())
        .onTapGesture { viewModel.onMiniPlayerChanged(false) }
        .accessibilityLabel("Expand to full screen")
    }

    // MARK: layouts

    private var tallLayout: some View {
        VStack(spacing: 0) {
            statusBar
            messageLine
            board(gap: 4, topSpacing: 10)
            bottomBar
        }
    }

    private var compactLayout: some View {
        VStack(spacing: 0) {
            compactStatusBar
            HStack(spacing: 0) {
                board(gap: 3, topSpacing: 6)
                actionRail
            }
        }
    }

    // MARK: chrome

    private var statusBar: some View {
        HStack {
            Text(moneyText(viewModel.bank))
                .font(.system(size: 19, weight: .bold))
            Spacer()
            Text("Moves \(viewModel.state.moveCount)")
                .font(.system(size: 15))
            Spacer()
            Text(viewModel.timerLabel)
                .font(.system(size: 15))
            Spacer()
            Button("Menu") { viewModel.dialog = .menu }
                .buttonStyle(BoxButtonStyle(ink: palette.ink, face: palette.surface))
        }
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 10)
        .frame(height: 46)
    }

    private var compactStatusBar: some View {
        HStack {
            Text(moneyText(viewModel.bank))
                .font(.system(size: 16, weight: .bold))
            Spacer()
            Text(viewModel.statusMessage ?? compactStatusDetail)
                .font(.system(size: 13))
                .lineLimit(1)
        }
        .foregroundStyle(palette.ink)
        .padding(.horizontal, 8)
        .frame(height: 30)
    }

    private var compactStatusDetail: String {
        var text = "Moves \(viewModel.state.moveCount)"
        if !viewModel.timerLabel.isEmpty { text += "  ·  \(viewModel.timerLabel)" }
        return text
    }

    private var messageLine: some View {
        Text(viewModel.statusMessage ?? " ")
            .font(.system(size: 13))
            .foregroundStyle(palette.ink)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .frame(height: 22)
    }

    private var bottomBar: some View {
        HStack(spacing: 6) {
            Button("Undo") { viewModel.onUndo() }
                .buttonStyle(BoxButtonStyle(enabled: viewModel.canUndo, ink: palette.ink, face: palette.surface))
                .frame(maxWidth: .infinity)
                .disabled(!viewModel.canUndo)
            Button("Hint") { viewModel.onHint() }
                .buttonStyle(BoxButtonStyle(ink: palette.ink, face: palette.surface))
                .frame(maxWidth: .infinity)
            if viewModel.autoCompleteAvailable {
                Button("Auto") { viewModel.onAutoComplete() }
                    .buttonStyle(BoxButtonStyle(ink: palette.ink, face: palette.surface))
                    .frame(maxWidth: .infinity)
            } else {
                let canDraw = !viewModel.state.stock.isEmpty || !viewModel.state.waste.isEmpty
                Button("Draw") { viewModel.onDraw() }
                    .buttonStyle(BoxButtonStyle(enabled: canDraw, ink: palette.ink, face: palette.surface))
                    .frame(maxWidth: .infinity)
                    .disabled(!canDraw)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
    }

    private var actionRail: some View {
        VStack(spacing: 5) {
            Button("Menu") { viewModel.dialog = .menu }
                .buttonStyle(BoxButtonStyle(fontSize: 13, ink: palette.ink, face: palette.surface))
                .frame(maxWidth: .infinity)
            Button("Undo") { viewModel.onUndo() }
                .buttonStyle(BoxButtonStyle(enabled: viewModel.canUndo, fontSize: 13, ink: palette.ink, face: palette.surface))
                .frame(maxWidth: .infinity)
                .disabled(!viewModel.canUndo)
            Button("Hint") { viewModel.onHint() }
                .buttonStyle(BoxButtonStyle(fontSize: 13, ink: palette.ink, face: palette.surface))
                .frame(maxWidth: .infinity)
            if viewModel.autoCompleteAvailable {
                Button("Auto") { viewModel.onAutoComplete() }
                    .buttonStyle(BoxButtonStyle(fontSize: 13, ink: palette.ink, face: palette.surface))
                    .frame(maxWidth: .infinity)
            } else {
                let canDraw = !viewModel.state.stock.isEmpty || !viewModel.state.waste.isEmpty
                Button("Draw") { viewModel.onDraw() }
                    .buttonStyle(BoxButtonStyle(enabled: canDraw, fontSize: 13, ink: palette.ink, face: palette.surface))
                    .frame(maxWidth: .infinity)
                    .disabled(!canDraw)
            }
            Spacer()
        }
        .frame(width: 84)
        .padding(.trailing, 4)
        .padding(.bottom, 4)
    }

    // MARK: board

    private func board(gap: CGFloat, topSpacing: CGFloat) -> some View {
        GeometryReader { geometry in
            let cardWidth = min(
                (geometry.size.width - gap * 6) / 7,
                geometry.size.height * 0.26 / CardMetrics.aspect
            )
            let cardHeight = cardWidth * CardMetrics.aspect
            let tableauHeight = max(geometry.size.height - cardHeight - topSpacing, cardHeight)

            VStack(spacing: topSpacing) {
                topRow(cardWidth: cardWidth, gap: gap)
                HStack(alignment: .top, spacing: gap) {
                    ForEach(0..<7, id: \.self) { column in
                        tableauColumn(column, cardWidth: cardWidth, available: tableauHeight)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 6)
    }

    /// Foundations (the ace shelf) left, deck right - the Android layout.
    private func topRow(cardWidth: CGFloat, gap: CGFloat) -> some View {
        HStack(spacing: gap) {
            ForEach(0..<4, id: \.self) { foundation in
                let isCursor = viewModel.cursor.zone == .foundation && viewModel.cursor.index == foundation
                let isSelected = viewModel.selection?.zone == .foundation
                    && viewModel.selection?.index == foundation
                Group {
                    if let top = viewModel.state.foundations[foundation].last {
                        CardFace(card: top, width: cardWidth, style: viewModel.settings.suitStyle)
                    } else {
                        EmptySlot(width: cardWidth, style: viewModel.settings.suitStyle, label: "A")
                    }
                }
                .cursorHighlight(isCursor, width: cardWidth, style: viewModel.settings.suitStyle)
                .selectionHighlight(isSelected, width: cardWidth, style: viewModel.settings.suitStyle)
                .onTapGesture { viewModel.onTap(Cursor(zone: .foundation, index: foundation)) }
            }

            Spacer(minLength: 0).frame(width: cardWidth)

            Group {
                if viewModel.state.stock.isEmpty {
                    EmptySlot(width: cardWidth, style: viewModel.settings.suitStyle, label: viewModel.state.waste.isEmpty ? "" : "R")
                } else {
                    CardBack(width: cardWidth, style: viewModel.settings.suitStyle, badge: "\(viewModel.state.stock.count)")
                }
            }
            .cursorHighlight(viewModel.cursor.zone == .stock, width: cardWidth, style: viewModel.settings.suitStyle)
            .onTapGesture { viewModel.onTap(Cursor(zone: .stock)) }

            Group {
                if let top = viewModel.state.waste.last {
                    CardFace(card: top, width: cardWidth, style: viewModel.settings.suitStyle)
                } else {
                    EmptySlot(width: cardWidth, style: viewModel.settings.suitStyle)
                }
            }
            .cursorHighlight(viewModel.cursor.zone == .waste, width: cardWidth, style: viewModel.settings.suitStyle)
            .selectionHighlight(viewModel.selection?.zone == .waste, width: cardWidth, style: viewModel.settings.suitStyle)
            .onTapGesture(count: 2) { viewModel.onSendToFoundation(Cursor(zone: .waste)) }
            .onTapGesture { viewModel.onTap(Cursor(zone: .waste)) }
        }
    }

    private func tableauColumn(_ column: Int, cardWidth: CGFloat, available: CGFloat) -> some View {
        let cards = viewModel.state.tableau[column]
        let cardHeight = cardWidth * CardMetrics.aspect
        let downCount = cards.filter { !$0.faceUp }.count
        let upCount = cards.count - downCount
        var downStep = cardHeight * 0.18
        var upStep = cardHeight * 0.34
        let needed = cardHeight + downStep * CGFloat(downCount) + upStep * CGFloat(max(upCount - 1, 0))
        if needed > available && cards.count > 1 {
            let scale = (available - cardHeight) / (needed - cardHeight)
            downStep *= scale
            upStep *= scale
        }
        let cursorHere = viewModel.cursor.zone == .tableau && viewModel.cursor.index == column
        let cursorCardIndex = cursorHere ? cards.count - 1 - viewModel.cursor.depth : -1

        var offsets: [CGFloat] = []
        var y: CGFloat = 0
        for card in cards {
            offsets.append(y)
            y += card.faceUp ? upStep : downStep
        }

        return ZStack(alignment: .top) {
            if cards.isEmpty {
                EmptySlot(width: cardWidth, style: viewModel.settings.suitStyle)
                    .cursorHighlight(cursorHere, width: cardWidth, style: viewModel.settings.suitStyle)
                    .onTapGesture { viewModel.onTap(Cursor(zone: .tableau, index: column)) }
            } else {
                ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                    let depth = cards.count - 1 - index
                    let isSelected = viewModel.selection?.zone == .tableau
                        && viewModel.selection?.index == column
                        && index >= (viewModel.selection?.cardIndex ?? Int.max)
                    Group {
                        if card.faceUp {
                            CardFace(card: card, width: cardWidth, style: viewModel.settings.suitStyle)
                        } else {
                            CardBack(width: cardWidth, style: viewModel.settings.suitStyle)
                        }
                    }
                    .cursorHighlight(cursorHere && index == cursorCardIndex, width: cardWidth, style: viewModel.settings.suitStyle)
                    .selectionHighlight(isSelected, width: cardWidth, style: viewModel.settings.suitStyle)
                    .offset(y: offsets[index])
                    .onTapGesture(count: 2) {
                        viewModel.onSendToFoundation(Cursor(zone: .tableau, index: column))
                    }
                    .onTapGesture {
                        viewModel.onTap(Cursor(zone: .tableau, index: column, depth: depth))
                    }
                }
            }
        }
        .frame(width: cardWidth, height: available, alignment: .top)
    }

    /// Normalize a key press to the same names the shared bindings use.
    private func keyName(for press: KeyPress) -> String {
        let character = press.key.character
        if character == KeyEquivalent.leftArrow.character { return "DPAD_LEFT" }
        if character == KeyEquivalent.rightArrow.character { return "DPAD_RIGHT" }
        if character == KeyEquivalent.upArrow.character { return "DPAD_UP" }
        if character == KeyEquivalent.downArrow.character { return "DPAD_DOWN" }
        if character == " " { return "SPACE" }
        if character == "\r" || character == "\n" { return "ENTER" }
        if character == KeyEquivalent.escape.character { return "X" }
        return press.characters.uppercased()
    }
}

/// The app's standard button: an ink border on the surface colour, with
/// no animation. Both colours come from the palette so it inverts in dark
/// mode along with everything else.
struct BoxButtonStyle: ButtonStyle {
    var enabled: Bool = true
    var fontSize: CGFloat = 15
    var ink: Color = .black
    var face: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        let tint = enabled ? ink : ink.opacity(0.4)
        return configuration.label
            .font(.system(size: fontSize, weight: .medium))
            .foregroundStyle(tint)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .overlay(Rectangle().stroke(tint, lineWidth: 1.5))
            .background(face)
    }
}

extension Notification.Name {
    static let deviceDidShake = Notification.Name("SolitaireDeviceDidShake")
}
