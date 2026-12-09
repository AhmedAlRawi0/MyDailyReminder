package com.buildnest.mydailyhadith.ui

import android.graphics.Matrix as AndroidMatrix
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Matrix
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.setFrom
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin

internal fun Modifier.quranPageTurn(
    sheet: GraphicsLayer,
    paper: Color,
    facing: Boolean,
    phase: () -> Float,
    startHeight: () -> Float,
    nextSheet: () -> GraphicsLayer?,
) = drawWithContent {
    // Keep the type live. The curl replays this display list through the bent surface.
    sheet.record { this@drawWithContent.drawContent() }
    val turn = phase()
    if (turn == 0f || size.width < 1 || size.height < 1) {
        drawLayer(sheet)
    } else {
        val bookWidth = if (facing) minOf(size.width, ReadingMeasure.spread.toPx()) else size.width
        val inset = (size.width - bookWidth) / 2
        val origin = if (turn > 0f) inset else size.width - inset
        val direction = if (turn > 0f) 1f else -1f
        val width = if (facing) bookWidth / 2 else bookWidth
        val progress = abs(turn).coerceIn(0f, 1f)
        val wave = sin(PI.toFloat() * progress).coerceAtLeast(0f)
        val radius = (width * .105f * wave).coerceAtLeast(1f)
        val crease = width * progress
        val tilt = (startHeight() - .5f) * width * .90f * wave
        val curl = PageCurl(origin, direction, width, size.height, crease - tilt, crease + tilt, radius)
        drawCurledSheet(curl, sheet, nextSheet(), paper, facing, progress)
    }
}

private data class PageCurl(
    val origin: Float, val direction: Float, val width: Float, val height: Float,
    val top: Float, val bottom: Float, val radius: Float,
) {
    val spine get() = x(width)
    fun x(distance: Float) = origin + direction * distance

    // d is the distance of a strip into the cylinder from its flat tangent.
    fun source(from: Float, to: Float) = floatArrayOf(
        x(top - from), 0f, x(top - to), 0f,
        x(bottom - to), height, x(bottom - from), height,
    )

    private fun project(distance: Float, crease: Float, y: Float): Offset {
        val angle = (distance / radius).coerceIn(0f, PI.toFloat())
        val folded = (distance - radius * PI.toFloat()).coerceAtLeast(0f)
        val lift = radius * (1f - cos(angle))
        return Offset(x(crease - radius * sin(angle) + folded), y + (y / height - .5f) * lift * .75f)
    }

    fun projected(from: Float, to: Float): FloatArray {
        val first = project(from, top, 0f)
        val second = project(to, top, 0f)
        val third = project(to, bottom, height)
        val fourth = project(from, bottom, height)
        return floatArrayOf(first.x, first.y, second.x, second.y, third.x, third.y, fourth.x, fourth.y)
    }

    fun liftedEdge() = Path().apply {
        var started = false
        for (step in 0..24) {
            val fraction = step / 24f
            val crease = top + (bottom - top) * fraction
            if (crease > 0f) {
                val point = project(crease, crease, height * fraction)
                if (started) lineTo(point.x, point.y) else moveTo(point.x, point.y)
                started = true
            }
        }
    }
}

private fun DrawScope.drawCurledSheet(
    curl: PageCurl, front: GraphicsLayer, reverse: GraphicsLayer?, paper: Color,
    facing: Boolean, progress: Float,
) {
    val free = curl.x(0f)
    val spine = curl.spine
    val left = minOf(free, spine)
    val right = maxOf(free, spine)
    val light = sin(PI.toFloat() * progress).coerceAtLeast(0f)
    val darkPaper = paper.luminance() < .3f

    // The revealed sheet stays still. Its shadow comes from the raised edge.
    val shadow = curl.radius * .95f
    val topShadow = (curl.top - curl.radius).coerceIn(0f, curl.width)
    val bottomShadow = (curl.bottom - curl.radius).coerceIn(0f, curl.width)
    val shadowPath = quad(floatArrayOf(
        curl.x(topShadow - shadow), 0f, curl.x(topShadow), 0f,
        curl.x(bottomShadow), curl.height, curl.x(bottomShadow - shadow), curl.height,
    ))
    clipRect(left = left, right = right) {
        val slope = (curl.x(bottomShadow) - curl.x(topShadow)) / curl.height
        val edge = Offset(curl.x((topShadow + bottomShadow) / 2), curl.height / 2)
        val normal = Offset(curl.direction, -slope * curl.direction) * (shadow / (1 + slope * slope))
        drawPath(shadowPath, Brush.linearGradient(
            listOf(Color.Transparent, Color.Black.copy(alpha = .32f * light)),
            start = edge - normal, end = edge,
        ))
    }

    // The opposite leaf of a spread stays bound until the turning leaf covers it.
    if (facing) {
        if (curl.direction > 0f) clipRect(left = spine) { drawLayer(front) }
        else clipRect(right = spine) { drawLayer(front) }
    }
    val flat = quad(floatArrayOf(
        curl.x(curl.top.coerceIn(0f, curl.width)), 0f, spine, 0f,
        spine, curl.height, curl.x(curl.bottom.coerceIn(0f, curl.width)), curl.height,
    ))
    clipPath(flat) { drawLayer(front) }

    val maxFold = maxOf(curl.top, curl.bottom)
    val flatBackStart = curl.radius * PI.toFloat()
    val curveEnd = minOf(maxFold, flatBackStart)
    val near = curl.radius * (PI.toFloat() / 2)
    val axis = AndroidMatrix()
    val matrix = Matrix()

    fun strip(from: Float, to: Float, back: Boolean, shade: Float) {
        if (to - from < .05f) return
        val vertices = curl.source(from, to)
        val projected = curl.projected(from, to)
        if (!axis.setPolyToPoly(vertices, 0, projected, 0, 4)) return
        matrix.setFrom(axis)
        withTransform({ transform(matrix) }) {
            clipRect(left = left, right = right) {
                clipPath(quad(vertices)) {
                    when {
                        !back -> drawLayer(front)
                        facing && reverse != null && reverse.size.width > 0 -> {
                            // The reverse of the turning leaf becomes the opposite page in the new spread.
                            scale(-1f, 1f, pivot = Offset(spine, 0f)) { drawLayer(reverse) }
                        }
                        else -> {
                            drawLayer(front)
                            drawRect(paper.copy(alpha = .94f))
                        }
                    }
                    if (back) drawRect(Color.White.copy(alpha = (if (darkPaper) .15f else .08f) * light))
                    drawRect(Color.Black.copy(alpha = shade))
                }
            }
        }
    }

    // Draw the near face first, then its reverse. The flat back needs only one projection.
    fun curve(from: Float, to: Float, back: Boolean) {
        if (from >= to) return
        val count = 9
        for (index in 0 until count) {
            val a = from + (to - from) * index / count
            val b = from + (to - from) * (index + 1) / count
            val incidence = abs(cos((a + b) / (2f * curl.radius)))
            val shade = (if (back) .08f else .02f) + (1 - incidence) * .24f
            strip(a, b, back, shade)
        }
    }
    curve(0f, minOf(near, curveEnd), back = false)
    curve(near, curveEnd, back = true)
    strip(flatBackStart, maxFold, back = true, shade = .08f * (1 - progress))
    drawPath(curl.liftedEdge(), Color.White.copy(alpha = (if (darkPaper) .34f else .65f) * light),
        style = Stroke(width = .75.dp.toPx()))
}

private fun quad(vertices: FloatArray) = Path().apply {
    moveTo(vertices[0], vertices[1])
    lineTo(vertices[2], vertices[3])
    lineTo(vertices[4], vertices[5])
    lineTo(vertices[6], vertices[7])
    close()
}
