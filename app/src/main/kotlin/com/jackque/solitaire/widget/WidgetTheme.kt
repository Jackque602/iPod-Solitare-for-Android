package com.jackque.solitaire.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import com.jackque.solitaire.R
import com.jackque.solitaire.engine.settings.Appearance
import com.jackque.solitaire.engine.settings.SuitStyle

/**
 * The widget's copy of the app's board palette. The widget draws into
 * bitmaps and RemoteViews rather than Compose, so it cannot read
 * `LocalBoardPalette`; these values are kept identical to
 * `BoardPalette.Light` / `BoardPalette.Dark` on purpose, so the panel and
 * the app look like the same game. The colours are written as literals
 * rather than parsed, so the whole class is usable from a plain JVM unit
 * test (android.graphics is only a stub there).
 */
data class WidgetTheme(
    /** Chrome over the table: status text, buttons, slot outlines. */
    val ink: Int,
    val surface: Int,
    val cardFace: Int,
    /** The default ink for a card's markings and border. */
    val cardInk: Int,
    val inverseInk: Int,
    val muted: Int,
    val red: Int,
    /** Rounded panel behind the whole widget. */
    val backgroundRes: Int,
    /** Outlined chip behind Undo/Auto/New. */
    val buttonRes: Int,
) {
    companion object {
        val Light = WidgetTheme(
            ink = Color.BLACK,
            surface = Color.WHITE,
            cardFace = Color.WHITE,
            cardInk = Color.BLACK,
            inverseInk = Color.WHITE,
            muted = 0xFF737373.toInt(),
            red = 0xFFC00014.toInt(),
            backgroundRes = R.drawable.widget_background,
            buttonRes = R.drawable.widget_button,
        )

        val Dark = WidgetTheme(
            ink = Color.WHITE,
            surface = 0xFF121212.toInt(),
            cardFace = 0xFF212121.toInt(),
            cardInk = Color.WHITE,
            inverseInk = 0xFF121212.toInt(),
            muted = 0xFF9E9E9E.toInt(),
            red = 0xFFFF7373.toInt(),
            backgroundRes = R.drawable.widget_background_dark,
            buttonRes = R.drawable.widget_button_dark,
        )

        /** Green felt, white cards - the same pair the app's theme uses. */
        val ClassicLight = Light.copy(
            ink = Color.WHITE,
            surface = 0xFF3E8E41.toInt(),
            backgroundRes = R.drawable.widget_background_classic,
            buttonRes = R.drawable.widget_button_classic,
        )

        /** Deeper felt and dark card faces, matching the app's theme. */
        val ClassicDark = ClassicLight.copy(
            surface = 0xFF1B5E20.toInt(),
            cardFace = 0xFF1F1F1F.toInt(),
            cardInk = 0xFFECECEC.toInt(),
            red = 0xFFFF6B6B.toInt(),
            backgroundRes = R.drawable.widget_background_classic_dark,
        )

        /**
         * The theme for the player's chosen [Appearance]. SYSTEM follows
         * the phone's night mode, read from [context] - which for a widget
         * is the host launcher's configuration, the same thing the user
         * sees behind the panel.
         */
        fun of(appearance: Appearance, style: SuitStyle, context: Context): WidgetTheme =
            of(appearance, style, night = isNightMode(context))

        /** The same choice without a [Context], so it can be unit-tested. */
        fun of(appearance: Appearance, style: SuitStyle, night: Boolean): WidgetTheme {
            val dark = when (appearance) {
                Appearance.LIGHT -> false
                Appearance.DARK -> true
                Appearance.SYSTEM -> night
            }
            return when {
                style == SuitStyle.CLASSIC && dark -> ClassicDark
                style == SuitStyle.CLASSIC -> ClassicLight
                dark -> Dark
                else -> Light
            }
        }

        private fun isNightMode(context: Context): Boolean =
            (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES
    }
}
