package com.buildnest.mydailyhadith.share

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import androidx.core.content.res.ResourcesCompat
import androidx.core.graphics.withTranslation
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.ui.TypefaceToken
import java.util.Locale
import kotlin.math.ceil

internal class PrintLayout(
    context: Context, val text: String, style: TypefaceToken, language: ContentLanguage,
    width: Int, color: Int, scale: Float, pixels: Float,
) {
    private val rtl = language == ContentLanguage.ar
    private val paint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        typeface = ResourcesCompat.getFont(context, style.font)
        textSize = style.size * scale * pixels
        textLocale = Locale.forLanguageTag(language.name)
        this.color = color
    }
    val layout: StaticLayout = StaticLayout.Builder.obtain(text, 0, text.length, paint, width)
        .setTextDirection(if (rtl) TextDirectionHeuristics.RTL else TextDirectionHeuristics.LTR)
        .setAlignment(Layout.Alignment.ALIGN_NORMAL)
        // Amiri's font-wide top includes unusually tall glyphs far beyond the line metrics.
        // Measure the glyphs actually being drawn to budget any outer padding.
        .setIncludePad(false)
        .apply { if (Build.VERSION.SDK_INT >= 28) setUseLineSpacingFromFallbacks(true) }
        .setLineSpacing(maxOf(0f, style.line * scale * pixels - paint.fontSpacing), 1f)
        .build()
    private val ink = if (Build.VERSION.SDK_INT >= 35) {
        val bounds = layout.computeDrawingBoundingBox()
        bounds.top to bounds.bottom
    } else {
        val bounds = Rect()
        var top = 0
        var bottom = layout.height
        for (line in 0 until layout.lineCount) {
            paint.getTextBounds(text, layout.getLineStart(line), layout.getLineVisibleEnd(line), bounds)
            val baseline = layout.getLineBaseline(line)
            top = minOf(top, baseline + bounds.top)
            bottom = maxOf(bottom, baseline + bounds.bottom)
        }
        top.toFloat() to bottom.toFloat()
    }
    private val topPadding = ceil(maxOf(0f, -ink.first)).toInt()
    val height = maxOf(layout.height, ceil(ink.second).toInt()) + topPadding
    val fitsWidth get() = (0 until layout.lineCount).all { layout.getLineMax(it) <= layout.width + 0.1f }

    fun draw(canvas: Canvas, x: Float, y: Float) {
        canvas.withTranslation(x, y + topPadding) { layout.draw(this) }
    }
}

internal fun drawDara(canvas: Canvas, x: Float, y: Float, size: Float, color: Int) {
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        this.color = color
        style = Paint.Style.STROKE
        strokeWidth = size * 0.08f
    }
    val radius = size / 2f
    canvas.drawCircle(x + radius, y + radius, radius - paint.strokeWidth / 2, paint)
    paint.style = Paint.Style.FILL
    canvas.drawCircle(x + radius, y + radius, radius * 0.30f, paint)
}

internal fun pixels(value: Float, factor: Float) = ceil(value * factor).toInt()
