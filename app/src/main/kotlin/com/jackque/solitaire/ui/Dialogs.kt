package com.jackque.solitaire.ui

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.jackque.solitaire.DialogState
import com.jackque.solitaire.GameViewModel
import com.jackque.solitaire.UiState
import com.jackque.solitaire.engine.DrawMode
import com.jackque.solitaire.engine.Scoring
import com.jackque.solitaire.engine.Suit
import com.jackque.solitaire.engine.achievements.AchievementId
import com.jackque.solitaire.engine.achievements.Achievements
import com.jackque.solitaire.engine.achievements.AchievementsState
import com.jackque.solitaire.engine.input.KeyAction
import com.jackque.solitaire.engine.settings.Appearance
import com.jackque.solitaire.engine.settings.SuitStyle
import com.jackque.solitaire.engine.settings.TimerDetail
import com.jackque.solitaire.engine.stats.Statistics
import com.jackque.solitaire.engine.stats.CompletedGame
import com.jackque.solitaire.ui.theme.EButton
import com.jackque.solitaire.ui.theme.LocalBoardPalette
import com.jackque.solitaire.ui.theme.tap
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@Composable
fun AppDialogs(s: UiState.Game, vm: GameViewModel) {
    when (val d = s.dialog) {
        null -> Unit
        is DialogState.Menu -> MenuDialog(s, vm)
        is DialogState.Settings -> SettingsDialog(s, vm)
        is DialogState.Stats -> StatsDialog(s, vm)
        is DialogState.Achievements -> AchievementsDialog(s, vm)
        is DialogState.GrandTour -> GrandTourDialog(s, vm)
        is DialogState.Controls -> ControlsDialog(s, vm)
        is DialogState.Rebind -> RebindDialog(s, vm, d)
        is DialogState.SeedEntry -> SeedDialog(s, vm)
        is DialogState.GameWon -> WonDialog(s, vm)
        is DialogState.ConfirmNewDeal -> ConfirmDialog(vm, d)
    }
}

/**
 * Shared dialog frame: a panel in the board's own two tones, with a thick
 * border and no scrim animation.
 * Hardware keys bubble to the ViewModel so MENU/CANCEL close the dialog
 * and key-capture works; [interceptKeys] is off for text entry.
 */
@Composable
private fun DialogShell(
    vm: GameViewModel,
    title: String,
    interceptKeys: Boolean = true,
    content: @Composable ColumnScope.() -> Unit,
) {
    Dialog(
        onDismissRequest = vm::closeDialog,
        properties = DialogProperties(dismissOnBackPress = true, dismissOnClickOutside = true),
    ) {
        val palette = LocalBoardPalette.current.onPanel()
        val focusRequester = remember { FocusRequester() }
        LaunchedEffect(Unit) { focusRequester.requestFocus() }
        val keyModifier = if (interceptKeys) {
            Modifier.onKeyEvent { event ->
                if (event.type == KeyEventType.KeyDown) vm.onKey(keyNameOf(event)) else false
            }
        } else {
            Modifier
        }
        Column(
            modifier = Modifier
                .widthIn(min = 280.dp, max = 380.dp)
                .heightIn(max = 560.dp)
                .background(palette.panel)
                .border(2.dp, palette.panelInk)
                .then(keyModifier)
                .focusRequester(focusRequester)
                .focusable()
                .padding(16.dp)
                .verticalScroll(rememberScrollState()),
        ) {
            Text(title, color = palette.panelInk, fontSize = 19.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(12.dp))
            CompositionLocalProvider(LocalBoardPalette provides palette) { content() }
        }
    }
}

@Composable
private fun MenuItem(text: String, enabled: Boolean = true, tag: String = "", onClick: () -> Unit) {
    EButton(
        text = text,
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 3.dp)
            .let { if (tag.isEmpty()) it else it.testTag(tag) },
        enabled = enabled,
        onClick = onClick,
    )
}

@Composable
private fun MenuDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "Solitaire") {
        MenuItem("Resume") { vm.closeDialog() }
        MenuItem("New Game", tag = "menu_new_game") { vm.onNewGameRequested(restart = false) }
        MenuItem("Restart This Deal") { vm.onNewGameRequested(restart = true) }
        MenuItem("New Game From Seed…") { vm.openDialog(DialogState.SeedEntry) }
        val nextMode = if (s.settings.drawMode == DrawMode.DRAW_ONE) DrawMode.DRAW_THREE else DrawMode.DRAW_ONE
        MenuItem("Draw Mode: ${label(s.settings.drawMode)} (tap for ${label(nextMode)})") {
            vm.onDrawModeChanged(nextMode)
        }
        MenuItem("Hint") { vm.closeDialog(); vm.onHint() }
        MenuItem("Auto-Complete", enabled = s.autoCompleteAvailable) {
            vm.closeDialog(); vm.onAutoComplete()
        }
        MenuItem("Statistics", tag = "menu_stats") { vm.openDialog(DialogState.Stats) }
        MenuItem("Achievements") { vm.openDialog(DialogState.Achievements) }
        MenuItem("Settings") { vm.openDialog(DialogState.Settings) }
        MenuItem("Controls") { vm.openDialog(DialogState.Controls) }
        if (s.settings.eInkMode) {
            MenuItem("Full Screen Refresh") { vm.closeDialog(); vm.onFullRefresh() }
        }
    }
}

private fun label(mode: DrawMode): String =
    if (mode == DrawMode.DRAW_ONE) "Draw 1" else "Draw 3"

@Composable
private fun SettingRow(labelText: String, value: String, onClick: () -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = labelText,
            modifier = Modifier.weight(1f),
            color = LocalBoardPalette.current.panelInk,
            fontSize = 15.sp,
        )
        EButton(text = value, onClick = onClick)
    }
}

@Composable
private fun SettingsDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "Settings") {
        val st = s.settings
        SettingRow("Theme", st.appearance.label) {
            val next = Appearance.entries[(st.appearance.ordinal + 1) % Appearance.entries.size]
            vm.onAppearanceChanged(next)
        }
        SettingRow("Mini player", if (st.miniPlayer) "On" else "Off") {
            vm.onMiniPlayerChanged(!st.miniPlayer)
        }
        Caption(
            "Mini player keeps the game in the bottom half of the screen for " +
                "one-handed play. Tap the strip above it to go back to full screen.",
        )
        Spacer(Modifier.height(6.dp))
        SettingRow("E-Ink mode", if (st.eInkMode) "On" else "Off") {
            vm.onEInkModeChanged(!st.eInkMode)
        }
        SettingRow("Red suits", st.suitStyle.label) {
            val next = SuitStyle.entries[(st.suitStyle.ordinal + 1) % SuitStyle.entries.size]
            vm.onSuitStyleChanged(next)
        }
        SettingRow("Timer", st.timerDetail.label) {
            val next = TimerDetail.entries[(st.timerDetail.ordinal + 1) % TimerDetail.entries.size]
            vm.onTimerDetailChanged(next)
        }
        SettingRow("Draw mode (next deal)", label(st.drawMode)) {
            val next = if (st.drawMode == DrawMode.DRAW_ONE) DrawMode.DRAW_THREE else DrawMode.DRAW_ONE
            vm.onDrawModeChanged(next)
        }
        Spacer(Modifier.height(8.dp))
        MenuItem("Keyboard Bindings") { vm.openDialog(DialogState.Rebind()) }
        MenuItem("Close") { vm.closeDialog() }
    }
}

private fun hms(totalSeconds: Long): String {
    val h = totalSeconds / 3600
    val m = (totalSeconds % 3600) / 60
    val sec = totalSeconds % 60
    return if (h > 0) "%d:%02d:%02d".format(h, m, sec) else "%d:%02d".format(m, sec)
}

@Composable
private fun StatRow(labelText: String, value: String) {
    val palette = LocalBoardPalette.current
    Row(Modifier.fillMaxWidth().padding(vertical = 1.dp)) {
        Text(labelText, Modifier.weight(1f), color = palette.panelInk, fontSize = 14.sp)
        Text(value, color = palette.panelInk, fontSize = 14.sp, fontWeight = FontWeight.Medium)
    }
}

/** Section heading inside a dialog. */
@Composable
private fun SectionHeading(text: String) {
    Text(
        text = text,
        color = LocalBoardPalette.current.panelInk,
        fontSize = 15.sp,
        fontWeight = FontWeight.Bold,
    )
}

/** Small print: explanations and dates. */
@Composable
private fun Caption(text: String, fontSize: TextUnit = 12.sp) {
    Text(text = text, color = LocalBoardPalette.current.muted, fontSize = fontSize)
}

/**
 * One row of a leaderboard: rank, the value it is ranked on, then the
 * other figure and the date. Mirrors the iOS board exactly.
 */
@Composable
private fun LeaderboardRow(rank: Int, value: String, detail: String, game: CompletedGame) {
    val palette = LocalBoardPalette.current
    val dateFormat = remember { SimpleDateFormat("MM-dd HH:mm", Locale.US) }
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = "$rank",
            modifier = Modifier.width(16.dp),
            color = palette.muted,
            fontSize = 13.sp,
            fontWeight = FontWeight.Bold,
        )
        Text(
            text = value,
            modifier = Modifier.weight(1f),
            color = palette.panelInk,
            fontSize = 14.sp,
            fontWeight = FontWeight.Medium,
        )
        Caption(detail + "  ·  " + dateFormat.format(Date(game.timestampMillis)), 11.sp)
    }
}

@Composable
private fun StatsDialog(s: UiState.Game, vm: GameViewModel) {
    val context = LocalContext.current
    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json"),
    ) { uri ->
        if (uri != null) {
            val json = vm.exportBackupJson()
            if (json != null) {
                try {
                    context.contentResolver.openOutputStream(uri)?.use { stream ->
                        stream.write(json.toByteArray(Charsets.UTF_8))
                    }
                    vm.notify("Gameplay data exported")
                } catch (e: Exception) {
                    vm.notify("Export failed")
                }
            }
        }
    }
    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument(),
    ) { uri ->
        if (uri != null) {
            try {
                val text = context.contentResolver.openInputStream(uri)
                    ?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }
                if (text != null && vm.importBackupJson(text)) {
                    vm.notify("Gameplay data imported")
                } else {
                    vm.notify("Import failed: not a valid backup file")
                }
            } catch (e: Exception) {
                vm.notify("Import failed")
            }
        }
    }

    DialogShell(vm, "Statistics") {
        val stats: Statistics = s.stats
        val completed = stats.gamesCompleted
        StatRow("Cumulative score", moneyText(stats.bank))
        StatRow("Highest score", moneyText(stats.highestBank))
        StatRow("Lowest score", moneyText(stats.lowestBank))
        Spacer(Modifier.height(6.dp))
        StatRow("Deals started", "${stats.gamesStarted}")
        StatRow("Wins", "${stats.wins}")
        StatRow("Losses", "${stats.losses}")
        if (completed > 0) {
            StatRow("Win rate", "${stats.wins * 100 / completed}%")
        }
        StatRow("Current win streak", "${stats.currentWinStreak}")
        StatRow("Best win streak", "${stats.bestWinStreak}")
        StatRow("Worst loss streak", "${stats.worstLossStreak}")
        Spacer(Modifier.height(6.dp))
        StatRow("Total moves", "${stats.totalMoves}")
        StatRow("Total time", hms(stats.totalTimeSeconds))
        StatRow("Foundation cards", "${stats.totalFoundationCards}")
        StatRow("Best game score", stats.bestGameScore?.let { money(it) } ?: "—")
        StatRow("Worst game score", stats.worstGameScore?.let { money(it) } ?: "—")
        StatRow("Average game score", stats.averageGameScore?.let { "%.1f".format(it) } ?: "—")
        val fastest = stats.fastestWins()
        val fewestMoves = stats.fewestMoveWins()
        if (fastest.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            SectionHeading("Fastest wins")
            fastest.forEachIndexed { index, game ->
                LeaderboardRow(
                    rank = index + 1,
                    value = hms(game.durationSeconds),
                    detail = "${game.moves} moves",
                    game = game,
                )
            }
        }
        if (fewestMoves.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            SectionHeading("Fewest moves to win")
            fewestMoves.forEachIndexed { index, game ->
                LeaderboardRow(
                    rank = index + 1,
                    value = "${game.moves} moves",
                    detail = hms(game.durationSeconds),
                    game = game,
                )
            }
            Spacer(Modifier.height(4.dp))
            Caption(
                "Both boards cover the ${Statistics.HISTORY_LIMIT} most recent " +
                    "completed games your history keeps.",
            )
        }
        if (stats.history.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            SectionHeading("Recent games")
            val dateFormat = remember { SimpleDateFormat("MM-dd HH:mm", Locale.US) }
            stats.history.take(10).forEach { game ->
                Text(
                    text = buildString {
                        append(if (game.won) "Won " else "Lost")
                        append("  ")
                        append(money(game.gameScore))
                        append("  ·  ${game.moves} moves  ·  ${hms(game.durationSeconds)}")
                        append("  ·  ")
                        append(dateFormat.format(Date(game.timestampMillis)))
                    },
                    color = LocalBoardPalette.current.panelInk,
                    fontSize = 12.sp,
                )
            }
        }
        Spacer(Modifier.height(8.dp))
        Caption(
            "Export saves statistics, settings and the deal in progress " +
                "to a file; import replaces them with a previously exported file.",
        )
        Spacer(Modifier.height(6.dp))
        MenuItem("Export Gameplay Data…") { exportLauncher.launch("solitaire-backup.json") }
        MenuItem("Import Gameplay Data…") { importLauncher.launch(arrayOf("application/json", "text/plain", "application/octet-stream")) }
        MenuItem("Close") { vm.closeDialog() }
    }
}

private fun money(value: Int): String = if (value < 0) "-$${-value}" else "+$$value"

@Composable
private fun AchievementsDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "Achievements") {
        val palette = LocalBoardPalette.current
        val achievements = s.stats.achievements
        val dateFormat = remember { SimpleDateFormat("yyyy-MM-dd", Locale.US) }
        AchievementId.entries.forEach { id ->
            val unlockedAt = achievements.unlocked[id]
            val isGrandTour = id == AchievementId.ACE_GRAND_TOUR
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .let { if (isGrandTour) it.tap { vm.openDialog(DialogState.GrandTour) } else it }
                    .padding(vertical = 5.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = id.title,
                        modifier = Modifier.weight(1f),
                        color = palette.panelInk,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                    )
                    Text(
                        text = when {
                            unlockedAt != null -> "★ " + dateFormat.format(Date(unlockedAt))
                            isGrandTour ->
                                "${achievements.aceConfigurationsSeen.size} / ${AchievementsState.ACE_CONFIGURATION_TOTAL}"
                            else -> "Not yet"
                        },
                        color = palette.panelInk,
                        fontSize = 12.sp,
                        fontWeight = if (unlockedAt != null) FontWeight.Bold else FontWeight.Normal,
                    )
                }
                Caption(id.description)
                if (isGrandTour) {
                    Text(
                        text = "Tap to see all 24 arrangements",
                        color = palette.panelInk,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Medium,
                    )
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        MenuItem("Close") { vm.closeDialog() }
    }
}

/**
 * One suit symbol. With a colour deck the red suits are simply red; in
 * every monochrome style they get an inverted badge, which is what keeps
 * them apart on a 1-bit panel.
 */
@Composable
private fun SuitMark(suit: Suit, style: SuitStyle) {
    val palette = LocalBoardPalette.current
    if (suit.isRed && style != SuitStyle.COLOR) {
        Box(
            modifier = Modifier
                .padding(horizontal = 1.dp)
                .background(palette.panelInk, RoundedCornerShape(30))
                .padding(horizontal = 2.dp),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = "${suit.symbol}",
                color = palette.panel,
                fontSize = 12.sp,
                fontWeight = FontWeight.Bold,
            )
        }
    } else {
        Text(
            "${suit.symbol}",
            modifier = Modifier.padding(horizontal = 1.dp),
            color = palette.inkFor(suit, style),
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
        )
    }
}

/** One of the 24 foundation arrangements: solid + check when collected. */
@Composable
private fun ConfigurationTile(code: String, done: Boolean, style: SuitStyle) {
    val palette = LocalBoardPalette.current
    val border = if (done) {
        Modifier.border(2.dp, palette.panelInk)
    } else {
        Modifier.drawBehind {
            drawRect(
                color = palette.muted,
                style = Stroke(
                    width = 1.dp.toPx(),
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(6f, 6f)),
                ),
            )
        }
    }
    Row(
        modifier = Modifier
            .padding(3.dp)
            .then(border)
            .padding(horizontal = 5.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        code.forEach { letter -> SuitMark(Suit.fromLetter(letter), style) }
        Text(
            text = if (done) " ✓" else "  ",
            color = palette.panelInk,
            fontSize = 11.sp,
            fontWeight = FontWeight.Bold,
        )
    }
}

@Composable
private fun GrandTourDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "Grand Tour") {
        val palette = LocalBoardPalette.current
        val style = s.settings.suitStyle
        val seen = s.stats.achievements.aceConfigurationsSeen
        Text(
            "${seen.size} / ${AchievementsState.ACE_CONFIGURATION_TOTAL} arrangements collected",
            color = palette.panelInk,
            fontSize = 14.sp,
            fontWeight = FontWeight.Bold,
        )
        Spacer(Modifier.height(4.dp))
        Caption(
            "Each tile is a final foundation order, left to right. " +
                "Solid tiles with a check are collected; dashed tiles are still needed.",
        )
        Spacer(Modifier.height(8.dp))
        val all = remember { Achievements.allFoundationConfigurations() }
        all.chunked(6).forEach { group ->
            // Six arrangements per leading suit, shown as a labeled section.
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Aces led by ", color = palette.panelInk, fontSize = 12.sp)
                SuitMark(Suit.fromLetter(group.first().first()), style)
            }
            group.chunked(3).forEach { row ->
                Row {
                    row.forEach { code ->
                        ConfigurationTile(code, done = code in seen, style = style)
                    }
                }
            }
            Spacer(Modifier.height(6.dp))
        }
        MenuItem("Back") { vm.openDialog(DialogState.Achievements) }
        MenuItem("Close") { vm.closeDialog() }
    }
}

@Composable
private fun ControlsDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "Controls") {
        Text(
            "Move the cursor over a pile, select it, then select a destination. " +
                "On the tableau, UP extends the picked-up run before leaving the column.",
            color = LocalBoardPalette.current.panelInk,
            fontSize = 13.sp,
        )
        Spacer(Modifier.height(8.dp))
        KeyAction.entries.forEach { action ->
            StatRow(action.label, s.settings.keyBindings.keysFor(action).joinToString(" / ").ifEmpty { "—" })
        }
        Spacer(Modifier.height(8.dp))
        MenuItem("Change Bindings") { vm.openDialog(DialogState.Rebind()) }
        MenuItem("Close") { vm.closeDialog() }
    }
}

@Composable
private fun RebindDialog(s: UiState.Game, vm: GameViewModel, d: DialogState.Rebind) {
    if (d.capturing != null) {
        DialogShell(vm, "Press a key") {
            Text(
                "Press the key to use for:\n${d.capturing.label}",
                color = LocalBoardPalette.current.panelInk,
                fontSize = 15.sp,
            )
            Spacer(Modifier.height(10.dp))
            MenuItem("Cancel") { vm.openDialog(DialogState.Rebind()) }
        }
        return
    }
    DialogShell(vm, "Keyboard Bindings") {
        KeyAction.entries.forEach { action ->
            Row(
                modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f)) {
                    Text(
                        text = action.label,
                        color = LocalBoardPalette.current.panelInk,
                        fontSize = 14.sp,
                    )
                    Caption(
                        s.settings.keyBindings.keysFor(action).joinToString(" / ")
                            .ifEmpty { "unbound" },
                    )
                }
                EButton("Set") { vm.onStartRebind(action) }
                Spacer(Modifier.width(6.dp))
                EButton("Clear") { vm.onClearBinding(action) }
            }
        }
        Spacer(Modifier.height(8.dp))
        MenuItem("Restore Defaults") { vm.onResetBindings() }
        MenuItem("Close") { vm.closeDialog() }
    }
}

@Composable
private fun SeedDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "New Game From Seed", interceptKeys = false) {
        val palette = LocalBoardPalette.current
        Text(
            "Current deal seed: ${s.state.seed}\n" +
                "The same seed always deals the same game. Starting a new deal costs \$52.",
            color = palette.panelInk,
            fontSize = 13.sp,
        )
        Spacer(Modifier.height(10.dp))
        var text by remember { mutableStateOf("") }
        var error by remember { mutableStateOf(false) }
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .border(1.5.dp, palette.panelInk)
                .padding(10.dp),
        ) {
            BasicTextField(
                value = text,
                onValueChange = { input ->
                    text = input.filter { it.isDigit() || it == '-' }
                    error = false
                },
                textStyle = TextStyle(color = palette.panelInk, fontSize = 16.sp),
                singleLine = true,
                modifier = Modifier.fillMaxWidth().testTag("seed_input"),
            )
        }
        if (error) {
            Spacer(Modifier.height(4.dp))
            Text("Enter a whole number", color = palette.panelInk, fontSize = 12.sp)
        }
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            EButton("Deal", Modifier.weight(1f)) {
                val seed = text.toLongOrNull()
                if (seed == null) error = true else vm.onNewGameWithSeed(seed)
            }
            EButton("Cancel", Modifier.weight(1f)) { vm.closeDialog() }
        }
    }
}

@Composable
private fun WonDialog(s: UiState.Game, vm: GameViewModel) {
    DialogShell(vm, "You Won!") {
        val palette = LocalBoardPalette.current
        Text(
            "This deal: +$${Scoring.WIN_NET}\n" +
                "Cumulative score: ${moneyText(s.bank)}\n" +
                "Moves: ${s.state.moveCount}   Time: ${hms(s.elapsedSeconds)}",
            modifier = Modifier.testTag("won_text"),
            color = palette.panelInk,
            fontSize = 15.sp,
        )
        Spacer(Modifier.height(10.dp))
        SectionHeading("Your record")
        val stats = s.stats
        StatRow("Games played", "${stats.gamesStarted}")
        StatRow("Games won", "${stats.wins}")
        if (stats.gamesCompleted > 0) {
            StatRow("Win rate", "${stats.wins * 100 / stats.gamesCompleted}%")
        }
        if (s.newAchievements.isNotEmpty()) {
            Spacer(Modifier.height(10.dp))
            Text(
                "Achievement" + (if (s.newAchievements.size > 1) "s" else "") + " unlocked:",
                color = palette.panelInk,
                fontSize = 14.sp,
                fontWeight = FontWeight.Bold,
            )
            s.newAchievements.forEach { id ->
                Text("★ ${id.title}", color = palette.panelInk, fontSize = 14.sp)
            }
        }
        Spacer(Modifier.height(12.dp))
        MenuItem("New Game", tag = "won_new_game") { vm.onNewGameConfirmed(restart = false) }
        if (s.newAchievements.isNotEmpty()) {
            MenuItem("Achievements") { vm.openDialog(DialogState.Achievements) }
        }
        MenuItem("View Board") { vm.closeDialog() }
    }
}

@Composable
private fun ConfirmDialog(vm: GameViewModel, d: DialogState.ConfirmNewDeal) {
    DialogShell(vm, if (d.restart) "Restart this deal?" else "Start a new game?") {
        Text(
            "The current deal counts as a loss and the next deal costs \$52.",
            color = LocalBoardPalette.current.panelInk,
            fontSize = 14.sp,
        )
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            EButton("Deal", Modifier.weight(1f).testTag("confirm_deal")) {
                vm.onNewGameConfirmed(d.restart)
            }
            EButton("Cancel", Modifier.weight(1f)) { vm.closeDialog() }
        }
    }
}
