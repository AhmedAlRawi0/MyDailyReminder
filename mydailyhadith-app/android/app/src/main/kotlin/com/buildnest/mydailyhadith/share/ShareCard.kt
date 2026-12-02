package com.buildnest.mydailyhadith.share

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.ui.graphics.toArgb
import androidx.core.content.FileProvider
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.*
import com.buildnest.mydailyhadith.ui.*
import java.io.File
import java.io.IOException

internal class ShareCard private constructor(
    private val width: Int, private val height: Int, private val rtl: Boolean, private val header: PrintLayout,
    private val blocks: List<Pair<PrintLayout, Int>>, private val footer: List<PrintLayout>,
) {
    fun write(context: Context): Intent {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        try {
            draw(Canvas(bitmap))
            val directory = File(context.cacheDir, "share").apply { mkdirs() }
            // Retain recent shares long enough for the receiving app to read them.
            val expired = System.currentTimeMillis() - 86_400_000L
            directory.listFiles()?.filter { it.lastModified() < expired }?.forEach(File::delete)
            val file = File.createTempFile("hadith-", ".png", directory)
            try {
                file.outputStream().use {
                    if (!bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)) throw IOException("PNG encoding failed")
                }
            } catch (error: IOException) {
                file.delete()
                throw error
            }
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", file)
            return Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                .apply { clipData = ClipData.newUri(context.contentResolver, "MyDailyHadith", uri) }
        } finally {
            bitmap.recycle()
        }
    }

    private fun draw(canvas: Canvas) {
        val palette = Palettes.day
        val pad = Spacing.space6.value * density
        val dara = Size.daraMd.value * density
        val gap = Spacing.space2.value * density
        canvas.drawColor(palette.paper.toArgb())
        drawDara(canvas, if (rtl) width - pad - dara else pad, pad, dara, palette.gold.toArgb())
        header.draw(canvas, if (rtl) pad else pad + dara + gap, pad + (dara - header.height).coerceAtLeast(0f) / 2)
        var y = pad + maxOf(dara, header.height.toFloat())
        for ((block, spaceAbove) in blocks) {
            y += spaceAbove
            block.draw(canvas, pad, y)
            y += block.height
        }
        val footerHeight = footer.sumOf { it.height }
        val footY = height - pad - footerHeight
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.hairline.toArgb(); strokeWidth = density }
        canvas.drawLine(pad, footY - gap, width - pad, footY - gap, paint)
        y = footY
        for (line in footer) {
            line.draw(canvas, pad, y)
            y += line.height
        }
    }

    companion object {
        private const val density = 3f

        fun fitting(context: Context, record: HadithRecord, language: ContentLanguage, showArabic: Boolean): ShareCard? {
            val link = record.link(language) ?: return null
            val palette = Palettes.day
            val width = pixels(ShareImageRule.width.toFloat(), density)
            val pad = pixels(Spacing.space6.value, density)
            val content = width - 2 * pad
            val dara = pixels(Size.daraMd.value, density)
            val gap = pixels(Spacing.space2.value, density)
            val translation = record.translation(language)
            val reference = record.source(language)
            val sourceLanguage = translation?.language ?: ContentLanguage.ar

            fun layout(text: String, type: TypefaceToken, lang: ContentLanguage, scale: Float = 1f,
                       color: Int = palette.ink.toArgb(), available: Int = content) =
                PrintLayout(context, text, type, lang, available, color, scale, density)

            val header = layout(
                context.getString(R.string.hadeethenc_no, record.id.toString()), Type.caption, language,
                color = palette.inkMuted.toArgb(), available = content - dara - gap,
            )
            val footer = listOf(
                layout("HadeethEnc.com", Type.caption, ContentLanguage.en, color = palette.inkMuted.toArgb()),
                layout(link, Type.caption, ContentLanguage.en, color = palette.lapis.toArgb()),
                layout(context.getString(R.string.app_name), Type.caption, language, color = palette.inkMuted.toArgb()),
            )
            val fixed = 2 * pad + maxOf(dara, header.height) + footer.sumOf { it.height } + 2 * gap
            fun blocks(scale: Float): List<Pair<PrintLayout, Int>> = buildList {
                record.arabic?.text?.takeIf { (showArabic || language == ContentLanguage.ar) && DisplayText.hasContent(it) }?.let {
                    add(layout(it, Type.hadithAr, ContentLanguage.ar, scale) to pixels(Spacing.space5.value, density))
                }
                translation?.fields?.text?.takeIf(DisplayText::hasContent)?.let {
                    if (translation.isFallback) {
                        add(layout(context.getString(R.string.english_translation), Type.label, language) to gap)
                    }
                    add(layout(it, Type.hadith, translation.language, scale) to pixels(Spacing.space5.value, density))
                }
                val cites = listOf(reference?.grade, reference?.takhrij).filterNotNull()
                    .map(DisplayText::unwrapped).filter(DisplayText::hasContent)
                if (cites.isNotEmpty()) {
                    add(layout(cites.joinToString(" · "), Type.caption, sourceLanguage, color = palette.inkMuted.toArgb()) to gap)
                }
            }

            var selected: List<Pair<PrintLayout, Int>> = emptyList()
            var height = 0
            ShareImageRule.scale { scale ->
                selected = blocks(scale)
                height = fixed + selected.sumOf { (block, space) -> block.height + space }
                if ((listOf(header) + footer + selected.map { it.first }).all(PrintLayout::fitsWidth)) height / density
                else Float.POSITIVE_INFINITY
            } ?: return null
            return ShareCard(width, maxOf(height, pixels(ShareImageRule.minHeight.toFloat(), density)),
                language == ContentLanguage.ar, header, selected, footer)
        }
    }
}
