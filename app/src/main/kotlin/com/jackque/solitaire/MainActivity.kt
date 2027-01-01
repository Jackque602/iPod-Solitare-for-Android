package com.jackque.solitaire

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.core.view.WindowCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.jackque.solitaire.data.DataStoreSolitaireStore
import com.jackque.solitaire.engine.settings.Appearance
import com.jackque.solitaire.engine.settings.SuitStyle
import com.jackque.solitaire.ui.SolitaireApp
import com.jackque.solitaire.ui.theme.SolitaireTheme
import com.jackque.solitaire.ui.theme.isDark

class MainActivity : ComponentActivity() {

    private val viewModel: GameViewModel by viewModels {
        GameViewModel.Factory(DataStoreSolitaireStore(applicationContext))
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Draw into the status-bar strip and the cutout area so the game's
        // own bar can sit on the true top row of the screen.
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        setContent {
            // The chosen appearance comes from the saved settings, so the
            // theme can only be resolved once they have loaded; until then
            // the window background (which follows the system) shows.
            val ui by viewModel.ui.collectAsStateWithLifecycle()
            val settings = (ui as? UiState.Game)?.settings
            val appearance = settings?.appearance ?: Appearance.SYSTEM
            val suitStyle = settings?.suitStyle ?: SuitStyle.INVERTED
            val dark = appearance.isDark()
            // The system bars are transparent, so their icons have to be
            // drawn in the opposite tone to the board behind them.
            LaunchedEffect(dark) {
                WindowCompat.getInsetsController(window, window.decorView).apply {
                    isAppearanceLightStatusBars = !dark
                    isAppearanceLightNavigationBars = !dark
                }
            }
            SolitaireTheme(appearance, suitStyle) {
                SolitaireApp(viewModel)
            }
        }
    }

    override fun onStart() {
        super.onStart()
        viewModel.onWindowActiveChanged(true)
    }

    override fun onStop() {
        // Persist immediately so a swipe-kill right after backgrounding
        // still finds the latest game on disk.
        viewModel.onWindowActiveChanged(false)
        super.onStop()
    }
}
