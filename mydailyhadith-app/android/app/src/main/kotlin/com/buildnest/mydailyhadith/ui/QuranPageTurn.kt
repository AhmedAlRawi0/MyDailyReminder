package com.buildnest.mydailyhadith.ui

import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipPath
import kotlin.math.abs

/** Reveals the underside of the sheet along the edge moving across the viewport. */
internal fun Modifier.quranPageTurn(paper: Color, ink: Color, phase: () -> Float) = drawWithContent {
    val displacement = phase()
    val progress = abs(displacement).coerceAtMost(1f)
    if (progress <= .002f) {
        drawContent()
    } else {
        val width = size.width
        val height = size.height
        val leftEdge = displacement > 0f
        val fold = width * progress * .47f
        fun x(value: Float) = if (leftEdge) width - value else value
        val top = x(width - fold * .32f)
        val bottom = x(width - fold)
        val crease = x(width - fold * .4f)
        val face = Path().apply {
            moveTo(top, 0f)
            quadraticTo(crease, height * .68f, bottom, height)
            lineTo(x(0f), height)
            lineTo(x(0f), 0f)
            close()
        }
        val back = Path().apply {
            moveTo(top, 0f)
            quadraticTo(crease, height * .68f, bottom, height)
            lineTo(x(width - fold * 1.25f), height)
            quadraticTo(x(width - fold * 1.66f), height * .47f, x(width - fold * .46f), 0f)
            close()
        }
        clipPath(face) { this@drawWithContent.drawContent() }
        drawPath(back, paper)
        drawPath(back, Brush.linearGradient(
            colors = listOf(ink.copy(alpha = .28f), ink.copy(alpha = .04f), paper),
            start = Offset(x(width - progress * width * .7f), height * .7f),
            end = Offset(x(width), height * .15f),
        ))
    }
}
