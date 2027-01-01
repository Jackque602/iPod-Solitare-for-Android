package com.jackque.solitaire.widget

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.DashPathEffect
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import com.jackque.solitaire.engine.Card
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
