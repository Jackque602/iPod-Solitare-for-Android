package com.jackque.solitaire.engine.art

import com.jackque.solitaire.engine.Rank
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * The pip layouts are shared by three renderers, so they are pinned
 * here rather than trusted to each one.
 */
class CardArtTest {

    @Test
    fun `every number card carries exactly its rank in pips`() {
        for (rank in Rank.entries) {
            if (CardArt.isCourt(rank)) continue
            assertEquals(rank.value, CardArt.pips(rank).size, "$rank should have ${rank.value} pips")
        }
    }

    @Test
    fun `court cards carry a portrait instead of pips`() {
        for (rank in listOf(Rank.JACK, Rank.QUEEN, Rank.KING)) {
            assertTrue(CardArt.isCourt(rank))
            assertTrue(CardArt.pips(rank).isEmpty(), "$rank should have no pips")
            assertTrue(CardArt.court(rank).isNotEmpty(), "$rank should have a portrait")
        }
        for (rank in Rank.entries.filterNot { CardArt.isCourt(it) }) {
            assertTrue(CardArt.court(rank).isEmpty(), "$rank should have no portrait")
        }
    }

    @Test
    fun `the ace is one pip in the middle of the card`() {
        val pips = CardArt.pips(Rank.ACE)
        assertEquals(listOf(CardArt.Pip(0.5f, 0.5f)), pips)
        assertTrue(CardArt.ACE_PIP_SCALE > CardArt.PIP_SCALE, "the ace's pip is the large one")
    }

    @Test
    fun `the four sits in the corners and the six fills both columns`() {
        // Two columns, two rows - no pip down the middle.
        val four = CardArt.pips(Rank.FOUR)
        assertEquals(setOf(CardArt.LEFT_COLUMN, CardArt.RIGHT_COLUMN), four.map { it.x }.toSet())
        assertEquals(2, four.map { it.y }.distinct().size)

        // Two columns, three rows.
        val six = CardArt.pips(Rank.SIX)
        assertEquals(setOf(CardArt.LEFT_COLUMN, CardArt.RIGHT_COLUMN), six.map { it.x }.toSet())
        assertEquals(3, six.map { it.y }.distinct().size)
    }

    @Test
    fun `the nine is four down each side with one in the middle`() {
        val nine = CardArt.pips(Rank.NINE)
        assertEquals(4, nine.count { it.x == CardArt.LEFT_COLUMN })
        assertEquals(4, nine.count { it.x == CardArt.RIGHT_COLUMN })
        assertEquals(listOf(0.5f), nine.filter { it.x == CardArt.CENTRE_COLUMN }.map { it.y })
    }

    @Test
    fun `the lower half of every card is mirrored`() {
        for (rank in Rank.entries) {
            for (pip in CardArt.pips(rank)) {
                assertEquals(
                    pip.y > 0.5f,
                    pip.upsideDown,
                    "$rank pip at ${pip.y} should ${if (pip.y > 0.5f) "" else "not "}be rotated",
                )
            }
        }
    }

    /**
     * The layouts are duplicated in Swift, so the numbers themselves are
     * asserted rather than just their shape: if either side is edited
     * alone, one of the two suites goes red.
     */
    @Test
    fun `the layouts match the Swift engine`() {
        assertEquals(0.30f, CardArt.LEFT_COLUMN)
        assertEquals(0.50f, CardArt.CENTRE_COLUMN)
        assertEquals(0.70f, CardArt.RIGHT_COLUMN)
        assertEquals(0.20f, CardArt.PIP_SCALE)
        assertEquals(0.46f, CardArt.ACE_PIP_SCALE)
        assertEquals(0.26f, CardArt.CORNER_RANK_SCALE)
        assertEquals(0.22f, CardArt.CORNER_PIP_SCALE)
        assertEquals(0.07f, CardArt.CORNER_X)
        assertEquals(0.03f, CardArt.CORNER_Y)

        // The nine's four rows, which are its own spacing.
        assertEquals(
            listOf(0.19f, 0.39f, 0.61f, 0.81f),
            CardArt.pips(Rank.NINE).filter { it.x == CardArt.LEFT_COLUMN }.map { it.y }.sorted(),
        )

        // And the court figures, by piece count.
        assertEquals(11, CardArt.court(Rank.KING).size)
        assertEquals(13, CardArt.court(Rank.QUEEN).size)
        assertEquals(11, CardArt.court(Rank.JACK).size)
    }

    @Test
    fun `all artwork stays inside the card`() {
        fun inside(v: Float, what: String) =
            assertTrue(v in 0f..1f, "$what is off the card at $v")

        for (rank in Rank.entries) {
            CardArt.pips(rank).forEach {
                inside(it.x, "$rank pip x")
                inside(it.y, "$rank pip y")
            }
            CardArt.court(rank).forEach { shape ->
                when (shape) {
                    is CardArt.Shape.Rect -> {
                        inside(shape.x, "$rank rect")
                        inside(shape.y + shape.height, "$rank rect bottom")
                    }
                    is CardArt.Shape.Ellipse -> {
                        inside(shape.cx - shape.rx, "$rank ellipse left")
                        inside(shape.cy + shape.ry, "$rank ellipse bottom")
                    }
                    is CardArt.Shape.Polygon -> shape.points.forEach { (x, y) ->
                        inside(x, "$rank polygon x")
                        inside(y, "$rank polygon y")
                    }
                }
            }
        }
    }
}
