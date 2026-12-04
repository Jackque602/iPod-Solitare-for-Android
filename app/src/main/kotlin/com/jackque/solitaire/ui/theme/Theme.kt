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

/**
 * The two-tone palette the whole game draws with. Light is the original
 * e-ink design - pure black on pure white; dark is its inverse, so the
 * card artwork keeps working without a second set of drawings.
 */
@Immutable
data class BoardPalette(
    /** Marks, text and borders. */
    val ink: Color,
    /** What sits behind the board. */
    val surface: Color,
    /** A card's face. */
    val cardFace: Color,
    /** Ink drawn on top of an inverted (ink-filled) card face. */
    val inverseInk: Color,
    /** Secondary text. */
    val muted: Color,
    /** The traditional-deck red, tuned for each appearance. */
    val red: Color,
) {
    /**
     * The ink a card's markings use, honouring the traditional-colour
     * style and the fully inverted red card.
     */
    fun cardInk(card: Card, style: SuitStyle): Color = when {
        style == SuitStyle.INVERTED && card.isRed -> inverseInk
        style == SuitStyle.COLOR && card.isRed -> red
        else -> ink
    }

    /** The same, for a bare suit glyph with no card behind it. */
    fun suitInk(suit: Suit, style: SuitStyle): Color =
        if (style == SuitStyle.COLOR && suit.isRed) red else ink

    companion object {
        val Light = BoardPalette(
            ink = Color.Black,
            surface = Color.White,
            cardFace = Color.White,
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
            cardFace = Color(0xFF212121),
            inverseInk = Color(0xFF121212),
            muted = Color(0xFF9E9E9E),
            // Lightened so red stays legible against a dark card face.
            red = Color(0xFFFF7373),
        )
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
    content: @Composable () -> Unit,
) {
    val dark = appearance.isDark()
    val palette = if (dark) BoardPalette.Dark else BoardPalette.Light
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
