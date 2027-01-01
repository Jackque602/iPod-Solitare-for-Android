package com.jackque.solitaire.widget

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import com.jackque.solitaire.engine.Card
import com.jackque.solitaire.engine.Rank
import com.jackque.solitaire.engine.art.CardArt
import com.jackque.solitaire.engine.settings.SuitStyle
import com.jackque.solitaire.engine.settings.usesRedInk

/**
 * Draws the widget board's cards as bitmaps in the same design language
 * as the app: bordered cards, hatched backs, and the player's chosen way
 * of telling the red suits apart. Selection is a thick dashed border.
 *
 * Every colour comes from a [WidgetTheme], so the panel follows the app's
 * light/dark setting; [SuitStyle] decides how a red card is marked.
 */
object BoardRenderer {

    /** How the cards are drawn: the palette plus the red-suit style. */
    data class Style(val theme: WidgetTheme, val suitStyle: SuitStyle)

    private fun paint(): Paint = Paint(Paint.ANTI_ALIAS_FLAG)

    private fun textPaint(sizePx: Float, color: Int): Paint = paint().apply {
        this.color = color
        textSize = sizePx
        typeface = Typeface.DEFAULT_BOLD
        textAlign = Paint.Align.CENTER
    }

    // RGB_565 halves the bytes of every bitmap, which matters: a whole
    // board of them has to fit through RemoteViews in one transaction.
    // The palette is near-monochrome, so the loss is invisible.
    private fun newBitmap(w: Int, h: Int, style: Style): Bitmap =
        Bitmap.createBitmap(maxOf(w, 8), maxOf(h, 8), Bitmap.Config.RGB_565).apply {
            eraseColor(style.theme.surface)
        }

    /** The character a suit is drawn with: a letter only in the LETTERS style. */
    private fun suitMark(card: Card, style: Style): Char =
        if (style.suitStyle == SuitStyle.LETTERS) card.suit.letter else card.suit.symbol

    private fun drawCardFace(canvas: Canvas, rect: RectF, card: Card, selected: Boolean, style: Style) {
        val theme = style.theme
        val corner = rect.width() * 0.10f
        val border = paint().apply {
            color = theme.cardInk
            this.style = Paint.Style.STROKE
            strokeWidth = rect.width() * 0.035f
        }
        val fill = paint().apply { color = theme.cardFace; this.style = Paint.Style.FILL }
        canvas.drawRoundRect(rect, corner, corner, fill)
        canvas.drawRoundRect(rect, corner, corner, border)

        if (style.suitStyle == SuitStyle.CLASSIC) {
            drawClassicFace(canvas, rect, card, style)
            if (selected) drawSelection(canvas, rect, style)
            return
        }

        // INVERTED fills the whole red card with ink and marks it in the
        // face colour; COLOR just inks the markings red. The remaining
        // styles leave the card plain and vary the glyph instead.
        val inverted = card.isRed && style.suitStyle == SuitStyle.INVERTED
        var ink = if (card.isRed && style.suitStyle.usesRedInk) theme.red else theme.cardInk
        if (inverted) {
            val inset = rect.width() * 0.07f
            val inner = RectF(rect.left + inset, rect.top + inset, rect.right - inset, rect.bottom - inset)
            canvas.drawRoundRect(inner, corner, corner, paint().apply { color = theme.cardInk })
            ink = theme.inverseInk
        }
        val label = "${card.rank.label}${suitMark(card, style)}"
        val text = textPaint(rect.width() * 0.34f, ink)
        if (card.isRed && style.suitStyle == SuitStyle.OUTLINE) {
            // Hollow markings: the same trick the app uses, so a red card
            // is still obvious at one bit of depth.
            text.style = Paint.Style.STROKE
            text.strokeWidth = rect.width() * 0.018f
        }
        canvas.drawText(label, rect.centerX(), rect.top + rect.width() * 0.42f, text)

        if (selected) drawSelection(canvas, rect, style)
    }

    /**
     * A traditional face, laid out from the same [CardArt] coordinates the
     * app and the iOS build use, so the widget shows the same deck.
     */
    private fun drawClassicFace(canvas: Canvas, rect: RectF, card: Card, style: Style) {
        val theme = style.theme
        val w = rect.width()
        val h = rect.height()
        val ink = if (card.isRed) theme.red else theme.cardInk

        // The corner mark: rank then pip, reading left to right.
        val rankPaint = textPaint(w * CardArt.CORNER_RANK_SCALE, ink).apply {
            textAlign = Paint.Align.LEFT
        }
        val pipPaint = textPaint(w * CardArt.CORNER_PIP_SCALE, ink).apply {
            textAlign = Paint.Align.LEFT
        }
        val cornerX = rect.left + w * CardArt.CORNER_X
        val cornerY = rect.top + h * CardArt.CORNER_Y - rankPaint.fontMetrics.ascent
        canvas.drawText(card.rank.label, cornerX, cornerY, rankPaint)
        canvas.drawText(
            card.suit.symbol.toString(),
            cornerX + rankPaint.measureText(card.rank.label) + w * 0.02f,
            cornerY,
            pipPaint,
        )

        if (CardArt.isCourt(card.rank)) {
            drawCourt(canvas, rect, card, style, ink)
            return
        }

        val scale = if (card.rank == Rank.ACE) CardArt.ACE_PIP_SCALE else CardArt.PIP_SCALE
        val body = textPaint(w * scale, ink)
        val glyph = card.suit.symbol.toString()
        // Centre each glyph on its position: drawText puts the baseline at
        // y, so lift it by half the glyph's height.
        val lift = (body.fontMetrics.ascent + body.fontMetrics.descent) / 2f
        for (pip in CardArt.pips(card.rank)) {
            val x = rect.left + w * pip.x
            val y = rect.top + h * pip.y
            if (pip.upsideDown) {
                canvas.save()
                canvas.rotate(180f, x, y)
                canvas.drawText(glyph, x, y - lift, body)
                canvas.restore()
            } else {
                canvas.drawText(glyph, x, y - lift, body)
            }
        }
    }

    /** The figure on a jack, queen or king. */
    private fun drawCourt(canvas: Canvas, rect: RectF, card: Card, style: Style, suitInk: Int) {
        val theme = style.theme
        val w = rect.width()
        val h = rect.height()
        fun x(v: Float) = rect.left + w * v
        fun y(v: Float) = rect.top + h * v

        for (shape in CardArt.court(card.rank)) {
            val color = when (shape.role) {
                CardArt.Role.INK -> theme.cardInk
                CardArt.Role.SUIT -> suitInk
                CardArt.Role.FACE -> theme.cardFace
            }
            val p = paint().apply {
                this.color = color
                this.style = if (shapeFilled(shape)) Paint.Style.FILL else Paint.Style.STROKE
                strokeWidth = (w * 0.02f).coerceAtLeast(1f)
            }
            when (shape) {
                is CardArt.Shape.Rect -> canvas.drawRoundRect(
                    RectF(x(shape.x), y(shape.y), x(shape.x + shape.width), y(shape.y + shape.height)),
                    w * 0.04f,
                    w * 0.04f,
                    p,
                )
                is CardArt.Shape.Ellipse -> canvas.drawOval(
                    RectF(
                        x(shape.cx - shape.rx),
                        y(shape.cy - shape.ry),
                        x(shape.cx + shape.rx),
                        y(shape.cy + shape.ry),
                    ),
                    p,
                )
                is CardArt.Shape.Polygon -> {
                    val path = Path()
                    shape.points.forEachIndexed { index, (px, py) ->
                        if (index == 0) path.moveTo(x(px), y(py)) else path.lineTo(x(px), y(py))
                    }
                    path.close()
                    canvas.drawPath(path, p)
                }
            }
        }
    }

    private fun shapeFilled(shape: CardArt.Shape): Boolean = when (shape) {
        is CardArt.Shape.Rect -> shape.filled
        is CardArt.Shape.Ellipse -> shape.filled
        is CardArt.Shape.Polygon -> shape.filled
    }

    private fun drawCardBack(canvas: Canvas, rect: RectF, style: Style) {
        val corner = rect.width() * 0.10f
        val fill = paint().apply { color = style.theme.cardFace; this.style = Paint.Style.FILL }
        canvas.drawRoundRect(rect, corner, corner, fill)
        val border = paint().apply {
            color = style.theme.cardInk
            this.style = Paint.Style.STROKE
            strokeWidth = rect.width() * 0.035f
        }
        canvas.drawRoundRect(rect, corner, corner, border)
        val hatch = paint().apply {
            color = style.theme.cardInk
            strokeWidth = rect.width() * 0.02f
        }
        val step = rect.width() * 0.16f
        var x = rect.left - rect.height()
        while (x < rect.right) {
            canvas.drawLine(x, rect.bottom, x + rect.height(), rect.top, hatch)
            x += step
        }
    }

    private fun drawEmpty(
        canvas: Canvas,
        rect: RectF,
        label: String,
        style: Style,
        selected: Boolean = false,
    ) {
        val corner = rect.width() * 0.10f
        val border = paint().apply {
            color = style.theme.ink
            this.style = Paint.Style.STROKE
            strokeWidth = rect.width() * 0.02f
        }
        canvas.drawRoundRect(rect, corner, corner, border)
        if (label.isNotEmpty()) {
            canvas.drawText(
                label,
                rect.centerX(),
                rect.centerY() + rect.width() * 0.12f,
                textPaint(rect.width() * 0.34f, style.theme.ink),
            )
        }
        if (selected) drawSelection(canvas, rect, style)
    }

    private fun drawSelection(canvas: Canvas, rect: RectF, style: Style) {
        // Drawn on top of a card, so it takes the card's ink: the chrome
        // ink is white on the green table and would vanish on a face.
        val stroke = paint().apply {
            color = style.theme.cardInk
            this.style = Paint.Style.STROKE
            strokeWidth = rect.width() * 0.07f
            pathEffect = DashPathEffect(floatArrayOf(rect.width() * 0.14f, rect.width() * 0.10f), 0f)
        }
        canvas.drawRect(rect, stroke)
    }

    /** Stock pile: back + remaining count, or the recycle hint when empty. */
    fun stockBitmap(remaining: Int, wasteNotEmpty: Boolean, w: Int, h: Int, style: Style): Bitmap {
        val bitmap = newBitmap(w, h, style)
        val canvas = Canvas(bitmap)
        val rect = RectF(1f, 1f, w - 1f, h - 1f)
        if (remaining > 0) {
            drawCardBack(canvas, rect, style)
            val badge = textPaint(w * 0.30f, style.theme.cardInk)
            val bg = paint().apply { color = style.theme.cardFace }
            canvas.drawRect(
                rect.centerX() - w * 0.24f, rect.centerY() - w * 0.20f,
                rect.centerX() + w * 0.24f, rect.centerY() + w * 0.14f, bg,
            )
            canvas.drawText("$remaining", rect.centerX(), rect.centerY() + w * 0.10f, badge)
        } else {
            drawEmpty(canvas, rect, if (wasteNotEmpty) "R" else "", style)
        }
        return bitmap
    }

    /** A single-card pile: waste top or a foundation top; empty slot otherwise. */
    fun topCardBitmap(
        card: Card?,
        emptyLabel: String,
        selected: Boolean,
        w: Int,
        h: Int,
        style: Style,
    ): Bitmap {
        val bitmap = newBitmap(w, h, style)
        val canvas = Canvas(bitmap)
        val rect = RectF(1f, 1f, w - 1f, h - 1f)
        if (card != null) drawCardFace(canvas, rect, card, selected, style)
        else drawEmpty(canvas, rect, emptyLabel, style, selected)
        return bitmap
    }

    /** One tableau column with overlapping cards; [selectedFrom] marks the picked-up run. */
    fun columnBitmap(
        cards: List<Card>,
        selectedFrom: Int?,
        w: Int,
        h: Int,
        style: Style,
    ): Bitmap {
        val bitmap = newBitmap(w, h, style)
        val canvas = Canvas(bitmap)
        if (cards.isEmpty()) {
            drawEmpty(
                canvas,
                RectF(1f, 1f, w - 1f, (w * 1.42f).coerceAtMost(h - 1f)),
                "",
                style,
                selectedFrom != null,
            )
            return bitmap
        }
        val cardH = (w * 1.42f).coerceAtMost(h * 0.6f)
        var downStep = cardH * 0.18f
        var upStep = cardH * 0.34f
        val downCount = cards.count { !it.faceUp }
        val upCount = cards.size - downCount
        val needed = cardH + downStep * downCount + upStep * maxOf(0, upCount - 1)
        if (needed > h && cards.size > 1) {
            val scale = (h - cardH) / (needed - cardH)
            downStep *= scale
            upStep *= scale
        }
        var y = 1f
        cards.forEachIndexed { index, card ->
            val rect = RectF(1f, y, w - 1f, y + cardH)
            if (card.faceUp) {
                drawCardFace(
                    canvas,
                    rect,
                    card,
                    selected = selectedFrom != null && index >= selectedFrom,
                    style = style,
                )
            } else {
                drawCardBack(canvas, rect, style)
            }
            y += if (card.faceUp) upStep else downStep
        }
        return bitmap
    }
}
