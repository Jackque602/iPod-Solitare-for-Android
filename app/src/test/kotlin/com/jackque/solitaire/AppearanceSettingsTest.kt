package com.jackque.solitaire

import com.jackque.solitaire.engine.settings.Appearance
import com.jackque.solitaire.engine.settings.SuitStyle
import com.jackque.solitaire.engine.settings.usesRedInk
import com.jackque.solitaire.widget.WidgetTheme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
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
        val plain = SuitStyle.INVERTED
        assertEquals(WidgetTheme.Light, WidgetTheme.of(Appearance.LIGHT, plain, night = true))
        assertEquals(WidgetTheme.Dark, WidgetTheme.of(Appearance.DARK, plain, night = false))
        assertEquals(WidgetTheme.Light, WidgetTheme.of(Appearance.SYSTEM, plain, night = false))
        assertEquals(WidgetTheme.Dark, WidgetTheme.of(Appearance.SYSTEM, plain, night = true))
    }

    @Test
    fun `the classic style puts the widget on a green table`() {
        val classic = WidgetTheme.of(Appearance.LIGHT, SuitStyle.CLASSIC, night = false)
        assertEquals(WidgetTheme.ClassicLight, classic)
        // The table is green, but the cards stay black on white in both
        // appearances - a real deck does not change colour.
        assertNotEquals(WidgetTheme.Light.surface, classic.surface)
        assertEquals(WidgetTheme.Light.cardFace, classic.cardFace)
        assertEquals(WidgetTheme.Light.cardInk, classic.cardInk)

        val classicDark = WidgetTheme.of(Appearance.SYSTEM, SuitStyle.CLASSIC, night = true)
        assertEquals(WidgetTheme.ClassicDark, classicDark)
        assertEquals(classic.cardFace, classicDark.cardFace)
        assertEquals(classic.cardInk, classicDark.cardInk)
        assertNotEquals(classic.surface, classicDark.surface)
    }

    @Test
    fun `the classic style is selectable and persists`() {
        val store = FakeSolitaireStore()
        val vm = createVm(store)
        vm.onSuitStyleChanged(SuitStyle.CLASSIC)
        dispatcher.scheduler.runCurrent()

        assertEquals(SuitStyle.CLASSIC, game(vm).settings.suitStyle)
        assertEquals(SuitStyle.CLASSIC, store.settings.suitStyle)
        // Cycling the setting has to reach it, which is how the Settings
        // dialog picks a style.
        assertTrue(SuitStyle.entries.contains(SuitStyle.CLASSIC))
    }

    @Test
    fun `only the colour decks use red ink`() {
        assertTrue(SuitStyle.COLOR.usesRedInk)
        assertTrue(SuitStyle.CLASSIC.usesRedInk)
        listOf(SuitStyle.INVERTED, SuitStyle.OUTLINE, SuitStyle.LETTERS, SuitStyle.FILLED)
            .forEach { assertFalse("$it should not use red ink", it.usesRedInk) }
    }

    @Test
    fun `dark mode darkens the classic cards, not just the felt`() {
        // The complaint this fixes: in classic dark only the table went
        // dark, leaving seven columns of white card on a dark screen.
        assertNotEquals(
            "the card face should follow the appearance",
            WidgetTheme.ClassicLight.cardFace,
            WidgetTheme.ClassicDark.cardFace,
        )
        assertNotEquals(
            "the felt should darken too",
            WidgetTheme.ClassicLight.surface,
            WidgetTheme.ClassicDark.surface,
        )
        // And the markings have to invert with it or they vanish.
        assertNotEquals(WidgetTheme.ClassicLight.cardInk, WidgetTheme.ClassicDark.cardInk)
        assertNotEquals(WidgetTheme.ClassicLight.red, WidgetTheme.ClassicDark.red)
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
