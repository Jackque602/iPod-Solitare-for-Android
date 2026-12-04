package com.jackque.solitaire

import com.jackque.solitaire.engine.settings.Appearance
import com.jackque.solitaire.widget.WidgetTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * The appearance and mini-player settings: that the ViewModel stores them
 * and that the widget's palette follows the chosen appearance. The board's
 * own drawing is Compose, so it is covered by the instrumented tests.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class AppearanceSettingsTest {

    private val dispatcher = StandardTestDispatcher()

    @Before
    fun setUp() = Dispatchers.setMain(dispatcher)

    @After
    fun tearDown() = Dispatchers.resetMain()

    private fun createVm(store: FakeSolitaireStore): GameViewModel {
        val vm = GameViewModel(store, clock = { 1_700_000_000_000 }, seedSource = { 42L })
        dispatcher.scheduler.runCurrent()
        return vm
    }

    private fun game(vm: GameViewModel): UiState.Game = vm.ui.value as UiState.Game

    @Test
    fun `appearance change is published and persisted`() {
        val store = FakeSolitaireStore()
        val vm = createVm(store)
        assertEquals(Appearance.SYSTEM, game(vm).settings.appearance)

        vm.onAppearanceChanged(Appearance.DARK)
        dispatcher.scheduler.runCurrent()

        assertEquals(Appearance.DARK, game(vm).settings.appearance)
        assertEquals(Appearance.DARK, store.settings.appearance)
    }

    @Test
    fun `mini player toggles and survives a reload`() {
        val store = FakeSolitaireStore()
        val vm = createVm(store)
        assertFalse(game(vm).settings.miniPlayer)

        vm.onMiniPlayerChanged(true)
        dispatcher.scheduler.runCurrent()
        assertTrue(game(vm).settings.miniPlayer)

        // A second ViewModel over the same store is what a relaunch sees.
        val reloaded = createVm(store)
        assertTrue(game(reloaded).settings.miniPlayer)
    }

    @Test
    fun `widget palette follows the chosen appearance`() {
        assertEquals(WidgetTheme.Light, WidgetTheme.of(Appearance.LIGHT, night = true))
        assertEquals(WidgetTheme.Dark, WidgetTheme.of(Appearance.DARK, night = false))
        assertEquals(WidgetTheme.Light, WidgetTheme.of(Appearance.SYSTEM, night = false))
        assertEquals(WidgetTheme.Dark, WidgetTheme.of(Appearance.SYSTEM, night = true))
    }

    @Test
    fun `dark palette inverts the light one`() {
        // Ink and surface swap tone; that inversion is the whole of dark
        // mode, which is why one set of card drawings covers both. The
        // ink drawn on top of an inverted card is the surface tone, so an
        // inverted red card reads as light-on-dark either way round.
        assertEquals(WidgetTheme.Light.surface, WidgetTheme.Dark.ink)
        assertEquals(WidgetTheme.Dark.surface, WidgetTheme.Dark.inverseInk)
        assertEquals(WidgetTheme.Light.surface, WidgetTheme.Light.inverseInk)
    }
}
