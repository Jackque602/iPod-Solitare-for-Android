package com.jackque.solitaire.engine.art

import com.jackque.solitaire.engine.Rank

/**
 * The geometry of a traditional card face, in normalised coordinates:
 * 0..1 across the card's width and height, origin at the top-left.
 *
 * It lives in the engine because three renderers have to agree on it -
 * Compose, the widget's `android.graphics` canvas, and SwiftUI - and
 * coordinates are the only part of a card that is neither a colour nor a
 * platform drawing call. Keeping them here is what stops the three decks
 * drifting apart.
 *
 * The layouts are the standard ones a real deck uses: pips in two outer
 * columns with the odd one down the middle, the lower half of the card
 * mirrored so the face reads the same either way up.
 */
object CardArt {

    /** Where the pips sit on a number card. */
    const val LEFT_COLUMN = 0.30f
    const val CENTRE_COLUMN = 0.50f
    const val RIGHT_COLUMN = 0.70f

    /**
     * One pip. [upsideDown] marks the pips in the lower half, which a
     * real deck rotates so the card reads the same from either end.
     */
    data class Pip(val x: Float, val y: Float, val upsideDown: Boolean = false)

    private const val TOP = 0.20f
    private const val UPPER = 0.36f
    private const val MIDDLE = 0.50f
    private const val LOWER = 0.64f
    private const val BOTTOM = 0.80f

    // The four-row spacing the nine and ten use down each outer column.
    private const val ROW_1 = 0.19f
    private const val ROW_2 = 0.39f
    private const val ROW_3 = 0.61f
    private const val ROW_4 = 0.81f

    private fun column(x: Float, vararg ys: Float): List<Pip> =
        ys.map { y -> Pip(x, y, upsideDown = y > MIDDLE) }

    private fun pair(vararg ys: Float): List<Pip> =
        ys.flatMap { y ->
            listOf(
                Pip(LEFT_COLUMN, y, upsideDown = y > MIDDLE),
                Pip(RIGHT_COLUMN, y, upsideDown = y > MIDDLE),
            )
        }

    /**
     * The pips on the body of a card. Empty for the court cards, which
     * carry a portrait instead; the ace's single pip is returned here too
     * but is drawn much larger - see [ACE_PIP_SCALE].
     */
    fun pips(rank: Rank): List<Pip> = when (rank) {
        Rank.ACE -> listOf(Pip(CENTRE_COLUMN, MIDDLE))
        Rank.TWO -> column(CENTRE_COLUMN, TOP, BOTTOM)
        Rank.THREE -> column(CENTRE_COLUMN, TOP, MIDDLE, BOTTOM)
        Rank.FOUR -> pair(TOP, BOTTOM)
        Rank.FIVE -> pair(TOP, BOTTOM) + Pip(CENTRE_COLUMN, MIDDLE)
        Rank.SIX -> pair(TOP, MIDDLE, BOTTOM)
        Rank.SEVEN -> pair(TOP, MIDDLE, BOTTOM) + Pip(CENTRE_COLUMN, UPPER)
        Rank.EIGHT -> pair(TOP, MIDDLE, BOTTOM) +
            listOf(Pip(CENTRE_COLUMN, UPPER), Pip(CENTRE_COLUMN, LOWER, upsideDown = true))
        Rank.NINE -> pair(ROW_1, ROW_2, ROW_3, ROW_4) + Pip(CENTRE_COLUMN, MIDDLE)
        Rank.TEN -> pair(ROW_1, ROW_2, ROW_3, ROW_4) +
            listOf(Pip(CENTRE_COLUMN, UPPER), Pip(CENTRE_COLUMN, LOWER, upsideDown = true))
        else -> emptyList()
    }

    /** True when [rank] carries a portrait rather than pips. */
    fun isCourt(rank: Rank): Boolean =
        rank == Rank.JACK || rank == Rank.QUEEN || rank == Rank.KING

    /** A body pip, as a fraction of the card's width. */
    const val PIP_SCALE = 0.20f

    /** The ace's single pip is drawn far larger than the rest. */
    const val ACE_PIP_SCALE = 0.46f

    /** The rank text in the corner, as a fraction of the card's width. */
    const val CORNER_RANK_SCALE = 0.26f

    /** The pip beside it, which sits a little smaller. */
    const val CORNER_PIP_SCALE = 0.22f

    /** Where the corner mark starts, as a fraction of width and height. */
    const val CORNER_X = 0.07f
    const val CORNER_Y = 0.03f

    // ------------------------------------------------------------------
    // Court cards
    // ------------------------------------------------------------------

    /** Which colour a court-card shape takes. */
    enum class Role {
        /** The card's dark ink: outlines and the figure's features. */
        INK,

        /** The suit's own colour - black suits ink, red suits red. */
        SUIT,

        /** The card's background, for the figure's face and highlights. */
        FACE,
    }

    /**
     * One piece of a court figure. Coordinates are normalised like the
     * pips. [filled] shapes are solid; the rest are outlines.
     */
    sealed interface Shape {
        val role: Role

        data class Rect(
            val x: Float,
            val y: Float,
            val width: Float,
            val height: Float,
            override val role: Role,
            val filled: Boolean = true,
        ) : Shape

        data class Ellipse(
            val cx: Float,
            val cy: Float,
            val rx: Float,
            val ry: Float,
            override val role: Role,
            val filled: Boolean = true,
        ) : Shape

        data class Polygon(
            val points: List<Pair<Float, Float>>,
            override val role: Role,
            val filled: Boolean = true,
        ) : Shape
    }

    /** The panel the portrait is framed in. */
    private val panel = Shape.Rect(0.13f, 0.21f, 0.74f, 0.72f, Role.INK, filled = false)

    /**
     * Original court artwork, drawn from a handful of primitives rather
     * than a bitmap so it stays crisp at any size and inverts cleanly in
     * dark mode. It is this game's own figure in the traditional style -
     * a crowned king and queen, a capped jack - not a copy of any
     * existing deck's illustration.
     */
    fun court(rank: Rank): List<Shape> = when (rank) {
        Rank.KING -> figure(headwear = crown(peaks = 3), beard = true)
        Rank.QUEEN -> figure(headwear = crown(peaks = 5), hair = true)
        Rank.JACK -> figure(headwear = cap())
        else -> emptyList()
    }

    private const val HEAD_CX = 0.50f
    private const val HEAD_CY = 0.465f
    private const val HEAD_RX = 0.100f
    private const val HEAD_RY = 0.115f

    // The headband every court card wears, which the crown or cap sits on.
    private const val BAND_Y = 0.318f
    private const val BAND_H = 0.034f

    private fun crown(peaks: Int): List<Shape> {
        // A zigzag of `peaks` points rising from a solid band.
        val left = HEAD_CX - 0.130f
        val right = HEAD_CX + 0.130f
        val top = BAND_Y - 0.068f
        val points = mutableListOf(left to BAND_Y)
        val step = (right - left) / peaks
        for (i in 0 until peaks) {
            points += (left + step * (i + 0.5f)) to top
            points += (left + step * (i + 1)) to BAND_Y
        }
        return listOf(
            Shape.Polygon(points, Role.SUIT),
            Shape.Rect(left, BAND_Y, right - left, BAND_H, Role.SUIT),
        )
    }

    private fun cap(): List<Shape> {
        val left = HEAD_CX - 0.125f
        val right = HEAD_CX + 0.125f
        return listOf(
            Shape.Polygon(
                listOf(
                    left + 0.012f to BAND_Y,
                    right - 0.012f to BAND_Y,
                    right - 0.045f to BAND_Y - 0.050f,
                    left + 0.055f to BAND_Y - 0.068f,
                ),
                Role.SUIT,
            ),
            Shape.Rect(left, BAND_Y, right - left, BAND_H, Role.SUIT),
        )
    }

    private fun figure(
        headwear: List<Shape>,
        beard: Boolean = false,
        hair: Boolean = false,
    ): List<Shape> {
        val shoulders = 0.630f
        val bottom = 0.915f
        val robe = Shape.Polygon(
            listOf(
                0.300f to shoulders,
                0.700f to shoulders,
                0.855f to bottom,
                0.145f to bottom,
            ),
            Role.SUIT,
        )
        // A light collar band across the top of the robe, and a neck
        // bridging it to the head. Both are in the card's own colour, so
        // they read as highlights in either appearance.
        val collar = Shape.Rect(0.300f, shoulders, 0.400f, 0.030f, Role.FACE)
        val neck = Shape.Rect(0.455f, 0.545f, 0.090f, 0.092f, Role.FACE)
        val head = Shape.Ellipse(HEAD_CX, HEAD_CY, HEAD_RX, HEAD_RY, Role.FACE)
        val headOutline = Shape.Ellipse(HEAD_CX, HEAD_CY, HEAD_RX, HEAD_RY, Role.INK, filled = false)
        val eyes = listOf(
            Shape.Ellipse(HEAD_CX - 0.038f, HEAD_CY - 0.028f, 0.0100f, 0.0125f, Role.INK),
            Shape.Ellipse(HEAD_CX + 0.038f, HEAD_CY - 0.028f, 0.0100f, 0.0125f, Role.INK),
        )
        val hairLocks = if (hair) {
            listOf(
                Shape.Ellipse(HEAD_CX - 0.098f, HEAD_CY + 0.035f, 0.038f, 0.080f, Role.SUIT),
                Shape.Ellipse(HEAD_CX + 0.098f, HEAD_CY + 0.035f, 0.038f, 0.080f, Role.SUIT),
            )
        } else {
            emptyList()
        }
        val mouth = if (beard) {
            // A short beard hanging from the chin: it frames the face
            // rather than covering it.
            Shape.Polygon(
                listOf(
                    HEAD_CX - 0.054f to HEAD_CY + 0.042f,
                    HEAD_CX + 0.054f to HEAD_CY + 0.042f,
                    HEAD_CX + 0.028f to HEAD_CY + 0.120f,
                    HEAD_CX - 0.028f to HEAD_CY + 0.120f,
                ),
                Role.INK,
            )
        } else {
            Shape.Rect(HEAD_CX - 0.023f, HEAD_CY + 0.045f, 0.046f, 0.009f, Role.INK)
        }
        return buildList {
            add(panel)
            add(robe)
            add(collar)
            add(neck)
            addAll(hairLocks)
            add(head)
            add(headOutline)
            addAll(eyes)
            add(mouth)
            addAll(headwear)
        }
    }
}
