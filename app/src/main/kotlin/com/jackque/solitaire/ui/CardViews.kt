package com.jackque.solitaire.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jackque.solitaire.engine.Card
import com.jackque.solitaire.engine.Rank
import com.jackque.solitaire.engine.Suit
import com.jackque.solitaire.engine.art.CardArt
import com.jackque.solitaire.engine.settings.SuitStyle
import com.jackque.solitaire.ui.theme.BoardPalette
import com.jackque.solitaire.ui.theme.LocalBoardPalette

/**
 * All card artwork is original and drawn with plain shapes and text for a
 * 1-bit monochrome display. "Red" suits (hearts/diamonds) are distinguished
 * without color, in the player's choice of style:
 *  - INVERTED: the whole red card is black with white markings - survives
 *    1-bit e-ink at any size, default
 *  - OUTLINE: red suit symbols are hollow outlines
 *  - LETTERS: S/H/D/C letters, red ones on a white-on-black badge
 *  - FILLED:  every suit solid (for regular LCDs)
 *  - COLOR:   a traditional deck with red hearts and diamonds (for colour
 *             screens; on a 1-bit panel red renders as a lighter grey)
 *  - CLASSIC: the same traditional deck, laid on a green table
 *
 * Every colour comes from the board palette, so the whole design inverts
 * in dark mode instead of needing a second set of drawings. Cards use the
 * palette's card ink rather than its chrome ink, which is what lets the
 * classic style keep black-on-white cards on a green table.
 */
object CardDesign {
    val corner = RoundedCornerShape(8)
}

private fun suitText(suit: Suit, style: SuitStyle): String = when (style) {
    SuitStyle.LETTERS -> suit.letter.toString()
    else -> suit.symbol.toString()
}

/** White-on-black letter badge for red suits in the LETTERS style. */
private fun isBadged(suit: Suit, style: SuitStyle): Boolean =
    style == SuitStyle.LETTERS && suit.isRed

/** Hollow glyphs for red suits in the OUTLINE style. */
private fun isHollow(suit: Suit, style: SuitStyle): Boolean =
    style == SuitStyle.OUTLINE && suit.isRed

@Composable
internal fun SuitGlyph(
    suit: Suit,
    style: SuitStyle,
    size: TextUnit,
    ink: Color? = null,
    bold: Boolean = true,
) {
    val palette = LocalBoardPalette.current
    val weight = if (bold) FontWeight.Bold else FontWeight.Normal
    val text = suitText(suit, style)
    val resolved = ink ?: palette.inkFor(suit, style)
    when {
        isBadged(suit, style) -> {
            Box(
                modifier = Modifier
                    .background(palette.cardInk, RoundedCornerShape(25))
                    .padding(horizontal = 2.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = text,
                    color = palette.cardFace,
                    fontSize = size,
                    fontWeight = weight,
                    maxLines = 1,
                )
            }
        }
        isHollow(suit, style) -> {
            // Stroke width scales with the glyph so the outline stays open
            // instead of filling in at small sizes.
            val strokeWidth = with(LocalDensity.current) { size.toPx() / 9f }
            Text(
                text = text,
                style = TextStyle(
                    color = resolved,
                    fontSize = size,
                    fontWeight = weight,
                    drawStyle = Stroke(width = strokeWidth),
                ),
                maxLines = 1,
            )
        }
        else -> Text(
            text = text,
            color = resolved,
            fontSize = size,
            fontWeight = weight,
            maxLines = 1,
        )
    }
}

@Composable
fun CardFace(
    card: Card,
    width: Dp,
    height: Dp,
    suitStyle: SuitStyle,
    modifier: Modifier = Modifier,
) {
    val palette = LocalBoardPalette.current
    val ink = palette.inkFor(card, suitStyle)
    Box(
        modifier = modifier
            .width(width)
            .height(height)
            .clip(CardDesign.corner)
            .background(palette.cardFace)
            .border(1.5.dp, palette.cardInk, CardDesign.corner),
    ) {
        if (suitStyle == SuitStyle.CLASSIC) {
            ClassicFace(card, width, height, ink)
        } else {
            EInkFace(card, width, suitStyle, ink, palette)
        }
    }
}

/**
 * The compact face the e-ink styles use: rank over a small pip in the
 * corner and one large pip opposite. Deliberately sparse - a traditional
 * pip layout turns to mush on a 1-bit panel at tableau size.
 */
@Composable
private fun BoxScope.EInkFace(
    card: Card,
    width: Dp,
    suitStyle: SuitStyle,
    ink: Color,
    palette: BoardPalette,
) {
    // In the INVERTED style the whole red card face is filled with ink and
    // the markings are drawn in the face colour - so in dark mode it turns
    // into a light card among dark ones. A thin rim of the face colour
    // keeps stacked cards and the cursor outline visible either way.
    if (suitStyle == SuitStyle.INVERTED && card.isRed) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(2.5.dp)
                .clip(RoundedCornerShape(15))
                .background(palette.cardInk),
        )
    }
    Column(
        modifier = Modifier
            .align(Alignment.TopStart)
            .padding(start = 4.dp, top = 2.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = card.rank.label,
            color = ink,
            fontSize = (width.value * 0.34f).sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
        )
        SuitGlyph(card.suit, suitStyle, (width.value * 0.30f).sp, ink)
    }
    Box(
        modifier = Modifier.align(Alignment.BottomEnd).padding(end = 5.dp, bottom = 3.dp),
    ) {
        SuitGlyph(card.suit, suitStyle, (width.value * 0.52f).sp, ink)
    }
}

/**
 * A traditional face: the rank and its pip side by side in the corner,
 * then the rank's own pip layout, or a portrait on a court card. Every
 * position comes from [CardArt], which the widget and the iOS build draw
 * from too, so all three decks are the same deck.
 */
@Composable
private fun BoxScope.ClassicFace(card: Card, width: Dp, height: Dp, ink: Color) {
    val w = width.value
    val h = height.value
    Row(
        modifier = Modifier
            .align(Alignment.TopStart)
            .offset(x = (w * CardArt.CORNER_X).dp, y = (h * CardArt.CORNER_Y).dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = card.rank.label,
            color = ink,
            fontSize = (w * CardArt.CORNER_RANK_SCALE).sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
        )
        Text(
            text = card.suit.symbol.toString(),
            color = ink,
            fontSize = (w * CardArt.CORNER_PIP_SCALE).sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
        )
    }

    if (CardArt.isCourt(card.rank)) {
        CourtPortrait(card, ink)
        return
    }

    // The pip layout proper. Each pip is placed by its centre, so the
    // glyph is offset by half its own box.
    val scale = if (card.rank == Rank.ACE) CardArt.ACE_PIP_SCALE else CardArt.PIP_SCALE
    val pipSize = w * scale
    for (pip in CardArt.pips(card.rank)) {
        Text(
            text = card.suit.symbol.toString(),
            color = ink,
            fontSize = pipSize.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            modifier = Modifier
                .align(Alignment.TopStart)
                .offset(
                    x = (w * pip.x - pipSize * 0.42f).dp,
                    y = (h * pip.y - pipSize * 0.72f).dp,
                )
                // A real deck turns the lower half of the card round.
                .rotate(if (pip.upsideDown) 180f else 0f),
        )
    }
}

/** The framed figure on a jack, queen or king. */
@Composable
private fun CourtPortrait(card: Card, ink: Color) {
    val palette = LocalBoardPalette.current
    Canvas(modifier = Modifier.fillMaxSize()) {
        val w = size.width
        val h = size.height
        val stroke = (w * 0.02f).coerceAtLeast(1f)
        for (shape in CardArt.court(card.rank)) {
            val color = when (shape.role) {
                CardArt.Role.INK -> palette.cardInk
                CardArt.Role.SUIT -> ink
                CardArt.Role.FACE -> palette.cardFace
            }
            when (shape) {
                is CardArt.Shape.Rect ->
                    if (shape.filled) {
                        drawRect(
                            color = color,
                            topLeft = Offset(shape.x * w, shape.y * h),
                            size = Size(shape.width * w, shape.height * h),
                        )
                    } else {
                        drawRect(
                            color = color,
                            topLeft = Offset(shape.x * w, shape.y * h),
                            size = Size(shape.width * w, shape.height * h),
                            style = Stroke(width = stroke),
                        )
                    }
                is CardArt.Shape.Ellipse -> {
                    val topLeft = Offset((shape.cx - shape.rx) * w, (shape.cy - shape.ry) * h)
                    val ovalSize = Size(shape.rx * 2 * w, shape.ry * 2 * h)
                    if (shape.filled) {
                        drawOval(color = color, topLeft = topLeft, size = ovalSize)
                    } else {
                        drawOval(
                            color = color,
                            topLeft = topLeft,
                            size = ovalSize,
                            style = Stroke(width = stroke),
                        )
                    }
                }
                is CardArt.Shape.Polygon -> {
                    val path = Path().apply {
                        shape.points.forEachIndexed { index, (px, py) ->
                            if (index == 0) moveTo(px * w, py * h) else lineTo(px * w, py * h)
                        }
                        close()
                    }
                    drawPath(
                        path = path,
                        color = color,
                        style = if (shape.filled) Fill else Stroke(width = stroke),
                    )
                }
            }
        }
    }
}

/** Face-down card: a diagonal-hatch pattern, readable at 1-bit depth. */
@Composable
fun CardBack(width: Dp, height: Dp, modifier: Modifier = Modifier) {
    val palette = LocalBoardPalette.current
    Box(
        modifier = modifier
            .width(width)
            .height(height)
            .clip(CardDesign.corner)
            .background(palette.cardFace)
            .border(1.5.dp, palette.cardInk, CardDesign.corner),
    ) {
        Canvas(modifier = Modifier.fillMaxSize().padding(4.dp)) {
            val step = 7.dp.toPx()
            var x = -size.height
            while (x < size.width) {
                drawLine(
                    color = palette.cardInk,
                    start = Offset(x, size.height),
                    end = Offset(x + size.height, 0f),
                    strokeWidth = 1.2.dp.toPx(),
                )
                x += step
            }
        }
    }
}

/** Empty pile slot: a thin dashed-look outline with an optional label. */
@Composable
fun EmptySlot(
    width: Dp,
    height: Dp,
    label: String = "",
    modifier: Modifier = Modifier,
) {
    val palette = LocalBoardPalette.current
    Box(
        modifier = modifier
            .width(width)
            .height(height)
            .clip(CardDesign.corner)
            .background(palette.surface)
            .border(1.dp, palette.ink, CardDesign.corner),
        contentAlignment = Alignment.Center,
    ) {
        if (label.isNotEmpty()) {
            Text(
                text = label,
                color = palette.ink,
                fontSize = (width.value * 0.4f).sp,
                fontWeight = FontWeight.Light,
            )
        }
    }
}
