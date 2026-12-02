package com.buildnest.mydailyhadith.daily

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.DpSize
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.ContentScale
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.padding
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.buildnest.mydailyhadith.MainActivity
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.*
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.contentLanguage
import com.buildnest.mydailyhadith.data.localizedContext
import com.buildnest.mydailyhadith.share.PrintLayout
import com.buildnest.mydailyhadith.share.drawDara
import com.buildnest.mydailyhadith.share.pixels
import com.buildnest.mydailyhadith.ui.*
import java.time.LocalDate
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

class HadithWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget = HadithWidget()

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        DailyJobs.ensureWidgetAlarm(context)
    }
}

class HadithWidget : GlanceAppWidget() {
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val data = withContext(Dispatchers.IO) { WidgetData.get(context) }
        val repository = AppRepository.get(context)
        provideContent {
            val revision by DailyJobs.widgetRevision.collectAsState()
            val settings by repository.settings.collectAsState()
            // Glance can keep this composition alive across updates. Re-read the date and locale.
            val localized = remember(revision) { localizedContext(context) }
            val language = contentLanguage(localized)
            val day = remember(revision) { DailyOrder.dayNumber(LocalDate.now()) }
            val systemNight = localized.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
            val night = settings.appearance == Settings.Appearance.night ||
                (settings.appearance == Settings.Appearance.system && systemNight)
            WidgetContent(localized, data, language, day, if (night) Palettes.night else Palettes.day)
        }
    }
}

private enum class Kind(val key: String) { small("androidSmall"), medium("androidMedium"), large("androidLarge") }

internal data class RenderedWidget(val id: Int, val description: String, val bitmap: Bitmap)

@Composable
private fun WidgetContent(context: Context, data: WidgetData, language: ContentLanguage, day: Int, palette: Palette) {
    val available = LocalSize.current
    val widget = remember(data, language, day, palette, available) {
        renderWidget(context, data, language, day, palette, available)
    }
    if (widget == null) {
        Box(
            GlanceModifier.fillMaxSize().background(palette.paper).padding(Spacing.space3)
                .clickable(actionStartActivity(android.content.Intent(context, MainActivity::class.java))),
            contentAlignment = Alignment.Center,
        ) { Text(context.getString(R.string.app_name), style = TextStyle(color = ColorProvider(palette.ink))) }
    } else {
        Image(
            ImageProvider(widget.bitmap), widget.description,
            modifier = GlanceModifier.fillMaxSize()
                .clickable(actionStartActivity(MainActivity.readerIntent(context, widget.id))),
            contentScale = ContentScale.FillBounds,
        )
    }
}

internal fun renderWidget(
    context: Context, data: WidgetData, language: ContentLanguage, day: Int, palette: Palette, size: DpSize,
): RenderedWidget? {
    val pool = data.languages.getValue(language)
    val kind = when {
        size.width.value >= 228 && size.height.value >= 260 -> Kind.large
        size.width.value >= 228 && size.height.value >= 120 -> Kind.medium
        else -> Kind.small
    }
    val factor = minOf(context.resources.displayMetrics.density, 2f, 600f / maxOf(size.width.value, size.height.value))
    val width = pixels(size.width.value, factor)
    val height = pixels(size.height.value, factor)
    for (form in Kind.entries.take(kind.ordinal + 1).asReversed()) {
        val entries = pool.pools.getValue(form.key)
        val start = WidgetPick(DailyPick(pool.order) { true }, entries.map(PoolEntry::id)).hadithId(day)
        val first = entries.indexOfFirst { it.id == start }
        if (first < 0) continue
        // Keep the daily choice where it fits. Other launchers and older Android text layouts can
        // wrap differently, so verify physical bounds before drawing even premeasured records.
        for (shift in entries.indices) {
            val entry = entries[(first + shift) % entries.size]
            val records = data.records.getValue(entry.id)
            renderCandidate(context, entry, records, language, form, palette, width, height, factor)?.let { return it }
        }
    }
    return null
}

private fun renderCandidate(
    context: Context, entry: PoolEntry, records: Map<ContentLanguage, WidgetRecord>, language: ContentLanguage,
    kind: Kind, palette: Palette, width: Int, height: Int, factor: Float,
): RenderedWidget? {
    val pad = pixels(Spacing.space3.value, factor)
    val gap = pixels(Spacing.space2.value, factor)
    val dara = pixels(Size.daraSm.value, factor)
    val content = width - 2 * pad
    if (content <= dara + gap || height <= 2 * pad) return null
    val record = records.getValue(language)
    val rtl = language == ContentLanguage.ar
    fun layout(text: String, type: TypefaceToken, lang: ContentLanguage, available: Int = content, supporting: Boolean = false) =
        PrintLayout(context, text, type, lang, available, (if (supporting) palette.inkMuted else palette.ink).toArgb(), 1f, factor)

    val titles = when {
        kind == Kind.small -> listOf(layout(record.title, if (rtl) Type.widgetTitleAr else Type.widgetTitleSm, language))
        kind == Kind.large && !rtl -> listOf(
            layout(records.getValue(ContentLanguage.ar).title, Type.hadithArCompact, ContentLanguage.ar),
            layout(record.title, Type.hadithCompact, language),
        )
        else -> listOf(layout(record.title, if (rtl) Type.hadithArCompact else Type.widgetTitle, language))
    }
    if (titles.any { !it.fitsWidth }) return null

    val prefixHeight = if (kind == Kind.small) dara + gap else 0
    val titleHeight = titles.sumOf { it.height } + (titles.size - 1) * gap
    val availableHeight = height - 2 * pad - prefixHeight - titleHeight
    val footer = if (kind == Kind.small) null else {
        val grade = DisplayText.unwrapped(record.grade)
        val takhrij = DisplayText.unwrapped(record.takhrij)
        val footerWidth = content - gap - dara
        val full = if (DisplayText.hasContent(takhrij)) "$grade · $takhrij" else grade
        fun measure(text: String) = layout(text, Type.caption, language, footerWidth, supporting = true)
        fun fits(line: PrintLayout) = line.fitsWidth && line.height <= availableHeight - gap &&
            line.layout.lineCount <= if (kind == Kind.medium) 1 else 2
        measure(full).takeIf(::fits) ?: measure(grade).takeIf(::fits) ?: return null
    }
    val footerHeight = footer?.let { gap + maxOf(dara, it.height) } ?: 0
    if (availableHeight < footerHeight) return null

    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = palette.paper.toArgb() }
    val radius = Radius.radiusLg.value * factor
    canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), radius, radius, paint)
    val leading = if (rtl) width - pad - dara else pad
    var y = (height - prefixHeight - titleHeight - footerHeight) / 2f
    if (kind == Kind.small) {
        drawDara(canvas, leading.toFloat(), y, dara.toFloat(), palette.gold.toArgb())
        paint.color = palette.gold.toArgb()
        paint.strokeWidth = factor
        val center = y + dara / 2f
        if (rtl) canvas.drawLine(pad.toFloat(), center, (leading - gap).toFloat(), center, paint)
        else canvas.drawLine((leading + dara + gap).toFloat(), center, (width - pad).toFloat(), center, paint)
        y += prefixHeight
    }
    for (title in titles) {
        title.draw(canvas, pad.toFloat(), y)
        y += title.height + gap
    }
    if (footer != null) {
        drawDara(canvas, leading.toFloat(), y, dara.toFloat(), palette.gold.toArgb())
        footer.draw(canvas, (if (rtl) pad else pad + dara + gap).toFloat(), y)
    }
    val description = (titles.map(PrintLayout::text) + listOfNotNull(footer?.text)).joinToString("\n")
    return RenderedWidget(entry.id, description, bitmap)
}
