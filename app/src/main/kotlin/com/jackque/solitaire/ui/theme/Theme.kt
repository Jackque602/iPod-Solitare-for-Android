package com.jackque.solitaire.ui.theme

import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jackque.solitaire.engine.Card
import com.jackque.solitaire.engine.Suit
import com.jackque.solitaire.engine.settings.Appearance
import com.jackque.solitaire.engine.settings.SuitStyle
import com.jackque.solitaire.engine.settings.usesRedInk

/**
 * The palette the whole game draws with. Light is the original e-ink
 * design - pure black on pure white; dark is its inverse, so the card
 * artwork keeps working without a second set of drawings. The classic
 * pair lays the same cards on a green table instead.
 *
 * [ink] and [cardInk] are separate because the two are not always the
 * same tone: on the green table the chrome is drawn to read against the
 * felt while the cards stay black-on-white, the way a real deck looks.
 */
@Immutable
data class BoardPalette(
    /** Chrome over the table: status text, buttons, slot outlines. */
    val ink: Color,
    /** What sits behind the board. */
    val surface: Color,
    /** Dialog panels, which never sit on the table. */
    val panel: Color,
    /** Text and borders on a [panel]. Not [ink]: see the class comment. */
    val panelInk: Color,
    /** A card's face. */
    val cardFace: Color,
    /** The default ink for a card's markings and border. */
    val cardInk: Color,
    /** Ink drawn on top of an inverted (ink-filled) card face. */
    val inverseInk: Color,
    /** Secondary text. */
    val muted: Color,
    /** The traditional-deck red, tuned for each appearance. */
    val red: Color,
) {
    /**
     * The ink a card's markings use, honouring the red-in-red styles and
     * the fully inverted red card.
     */
    fun inkFor(card: Card, style: SuitStyle): Color = when {
        style == SuitStyle.INVERTED && card.isRed -> inverseInk
        style.usesRedInk && card.isRed -> red
        else -> cardInk
    }

    /** The same, for a bare suit glyph with no card behind it. */
    fun inkFor(suit: Suit, style: SuitStyle): Color =
        if (style.usesRedInk && suit.isRed) red else cardInk

    /**
     * The same palette as seen from inside a dialog, where the panel -
     * not the table and not a card - is what everything is drawn on.
     * Dialogs provide this so shared pieces like [EButton] and the suit
     * glyphs pick up the right tones without taking a parameter.
     */
    fun onPanel(): BoardPalette =
        copy(ink = panelInk, surface = panel, cardInk = panelInk, cardFace = panel)

    companion object {
        val Light = BoardPalette(
            ink = Color.Black,
            surface = Color.White,
            panel = Color.White,
            panelInk = Color.Black,
            cardFace = Color.White,
            cardInk = Color.Black,
            inverseInk = Color.White,
            muted = Color(0xFF737373),
            // A deep playing-card red that still reads on a grey panel.
            red = Color(0xFFC00014),
        )

        val Dark = BoardPalette(
            ink = Color.White,
            // Not pure black: a near-black surface keeps white cards from
            // glaring and lets the card borders show.
            surface = Color(0xFF121212),
            panel = Color(0xFF212121),
            panelInk = Color.White,
            cardFace = Color(0xFF212121),
            cardInk = Color.White,
            inverseInk = Color(0xFF121212),
            muted = Color(0xFF9E9E9E),
            // Lightened so red stays legible against a dark card face.
            red = Color(0xFFFF7373),
        )

        /**
         * The classic table: white cards with black pips and red hearts
         * and diamonds, laid on green felt.
         */
        val ClassicLight = Light.copy(
            surface = Color(0xFF3E8E41),
            // White chrome on the felt: black would disappear into it.
            // The panel keeps its own ink, so dialogs stay readable.
            ink = Color.White,
        )

        /**
         * The same table at night. The felt deepens and the cards go with
         * it: a traditional face is mostly white, and seven columns of it
         * is a lot of light to put on a dark screen. The pips keep their
         * own colours against the darker face - black suits turn pale,
         * red suits lighten just enough to stay red rather than pink.
         */
        val ClassicDark = ClassicLight.copy(
            surface = Color(0xFF1B5E20),
            cardFace = Color(0xFF1F1F1F),
            cardInk = Color(0xFFECECEC),
            inverseInk = Color(0xFF1F1F1F),
            red = Color(0xFFFF6B6B),
            panel = Dark.panel,
            panelInk = Dark.panelInk,
            muted = Dark.muted,
        )

        /** The palette for an appearance and a card style together. */
        fun of(dark: Boolean, style: SuitStyle): BoardPalette = when {
            style == SuitStyle.CLASSIC && dark -> ClassicDark
            style == SuitStyle.CLASSIC -> ClassicLight
            dark -> Dark
            else -> Light
        }
    }
}

/** Every composable reads the palette from here. */
val LocalBoardPalette = compositionLocalOf { BoardPalette.Light }

/** True when the game is currently drawing dark. */
@Composable
fun Appearance.isDark(): Boolean = when (this) {
    Appearance.SYSTEM -> isSystemInDarkTheme()
    Appearance.LIGHT -> false
    Appearance.DARK -> true
}

private fun colorScheme(palette: BoardPalette, dark: Boolean) =
    if (dark) {
        darkColorScheme(
            primary = palette.ink,
            onPrimary = palette.surface,
            secondary = palette.ink,
            onSecondary = palette.surface,
            background = palette.surface,
            onBackground = palette.ink,
            surface = palette.surface,
            onSurface = palette.ink,
            surfaceVariant = palette.surface,
            onSurfaceVariant = palette.ink,
            outline = palette.ink,
            error = palette.ink,
            onError = palette.surface,
        )
    } else {
        lightColorScheme(
            primary = palette.ink,
            onPrimary = palette.surface,
            secondary = palette.ink,
            onSecondary = palette.surface,
            background = palette.surface,
            onBackground = palette.ink,
            surface = palette.surface,
            onSurface = palette.ink,
            surfaceVariant = palette.surface,
            onSurfaceVariant = palette.ink,
            outline = palette.ink,
            error = palette.ink,
            onError = palette.surface,
        )
    }

/**
 * Strict two-tone theme: no tonal surfaces, no elevation tints, and
 * (throughout the app) no ripples and no animations - composables use
 * [tap], which draws no indication.
 */
@Composable
fun SolitaireTheme(
    appearance: Appearance = Appearance.LIGHT,
    suitStyle: SuitStyle = SuitStyle.INVERTED,
    content: @Composable () -> Unit,
) {
    val dark = appearance.isDark()
    val palette = BoardPalette.of(dark, suitStyle)
    CompositionLocalProvider(LocalBoardPalette provides palette) {
        MaterialTheme(colorScheme = colorScheme(palette, dark), content = content)
    }
}

/** Click without ripple or any other animated indication (e-ink friendly). */
fun Modifier.tap(enabled: Boolean = true, onClick: () -> Unit): Modifier = this.then(
    Modifier.clickable(
        interactionSource = null,
        indication = null,
        enabled = enabled,
        onClick = onClick,
    )
)

/**
 * The app's standard button: an ink border on the surface colour, with a
 * large touch target. Focus (from the hardware keyboard) is shown by a
 * thicker border.
 */
@Composable
fun EButton(
    text: String,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    fontSize: TextUnit = 15.sp,
    onClick: () -> Unit,
) {
    val palette = LocalBoardPalette.current
    val tint = if (enabled) palette.ink else palette.muted
    Box(
        modifier = modifier
            .border(1.5.dp, tint)
            .tap(enabled = enabled, onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = text,
            color = tint,
            fontSize = fontSize,
            fontWeight = FontWeight.Medium,
            maxLines = 1,
        )
    }
}

/** Uniform border width used for the keyboard cursor. */
val CursorBorder: Dp = 3.dp
