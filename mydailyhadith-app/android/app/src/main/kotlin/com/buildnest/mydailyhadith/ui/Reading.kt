package com.buildnest.mydailyhadith.ui

import android.icu.text.DateFormat
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.*
import com.buildnest.mydailyhadith.data.HadithDatabase
import java.time.LocalDate
import java.time.ZoneId
import java.util.Date
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

@Composable
internal fun TodayScreen(
    db: HadithDatabase, date: LocalDate, offset: Int, language: ContentLanguage, locale: Locale,
    settings: Settings, saved: SavedLibrary, changeSaved: ((SavedLibrary) -> SavedLibrary) -> Unit,
    onReader: (List<Int>, Int) -> Unit, step: (Int) -> Unit, reset: () -> Unit,
) {
    val order = remember(db, language) { db.dailyOrder(language) }
    val index = DailyOrder.index(DailyOrder.dayNumber(date) + offset, order.size)
    val id = index?.let(order::get)
    val shownDate = remember(date, offset, locale) { localizedDate(date.plusDays(offset.toLong()), locale) }
    val loaded by loadRecord(db, id)
    val record = loaded?.takeIf { it.id == id }
    val spread = supportsSpread(settings)
    key(id) {
        Page(if (spread && record.hasTwoLanguages(language, settings)) ReadingMeasure.spread else ReadingMeasure.single) {
            Heading(stringResource(R.string.today), display = true)
            if (record != null && index != null) {
                val visible = remember { MutableTransitionState(false).apply { targetState = true } }
                AnimatedVisibility(visible, enter = fadeIn(tween(250))) {
                    CardPanel {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                            Dara()
                            Label(shownDate, Type.caption, color = colors.inkMuted)
                        }
                        val hint = stringResource(R.string.opens_the_hadith_with_its_explanation)
                        Column(
                            Modifier.clickable(onClickLabel = hint) { onReader(order, index) }.semantics(mergeDescendants = true) {},
                            verticalArrangement = Arrangement.spacedBy(Spacing.space5),
                        ) {
                            HadithText(record, language, settings, spread)
                            RecordSource(record, language)
                        }
                        RecordLink(record, language)
                        Divider()
                        HadithActions(record, language, settings.showArabic, saved, changeSaved)
                    }
                }
                ReadingSteps(true, true, step)
                if (offset != 0) Quiet(stringResource(R.string.back_to_today), reset)
            } else if (id == null) {
                Label(stringResource(R.string.no_hadith_for_this_day))
            } else CircularProgressIndicator()
        }
    }
}

internal fun localizedDate(date: LocalDate, locale: Locale): String {
    val calendarLocale = if (locale.language == "ar" && locale.country == "SA" && locale.getUnicodeLocaleType("ca") == null) {
        Locale.Builder().setLocale(locale).setUnicodeLocaleKeyword("ca", "islamic-umalqura").build()
    } else locale
    return DateFormat.getDateInstance(DateFormat.LONG, calendarLocale).format(
        Date.from(date.atStartOfDay(ZoneId.systemDefault()).toInstant()),
    )
}

@Composable
internal fun ReaderScreen(
    db: HadithDatabase, id: Int?, language: ContentLanguage, settings: Settings, saved: SavedLibrary,
    changeSaved: ((SavedLibrary) -> SavedLibrary) -> Unit, changeSettings: ((Settings) -> Settings) -> Unit,
    onTopics: (Int) -> Unit, canPrevious: Boolean, canNext: Boolean, onStep: (Int) -> Unit,
) {
    val loaded by loadRecord(db, id)
    val record = loaded?.takeIf { it.id == id }
    val topics by produceState(emptyList(), db, id) {
        value = withContext(Dispatchers.IO) { id?.let(db::topicsFor).orEmpty() }
    }
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val swipeDistance = with(LocalDensity.current) { Spacing.space7.toPx() }
    val step by rememberUpdatedState(onStep)
    val spread = supportsSpread(settings)
    if (record == null) {
        Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
            if (id == null) Label(stringResource(R.string.no_hadith_for_this_day)) else CircularProgressIndicator()
        }
        return
    }
    // Keep reader position when editing a note or changing text size. A different hadith starts at the top.
    key(id) {
        Box(Modifier.fillMaxSize().pointerInput(rtl, swipeDistance) {
            var distance = 0f
            detectHorizontalDragGestures(
                onDragStart = { distance = 0f },
                onDragEnd = {
                    val logical = if (rtl) -distance else distance
                    if (logical > swipeDistance) step(-1)
                    else if (logical < -swipeDistance) step(1)
                },
            ) { change, amount ->
                change.consume()
                distance += amount
            }
        }) {
            Page(if (spread && record.hasTwoLanguages(language, settings)) ReadingMeasure.spread else ReadingMeasure.single) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Dara()
                    Spacer(Modifier.width(Spacing.space2))
                    Label(stringResource(R.string.hadeethenc_no, record.id.toString()), Type.caption, Modifier.weight(1f))
                    var textSize by remember { mutableStateOf(false) }
                    Quiet(stringResource(R.string.text_size), { textSize = true })
                    if (textSize) AlertDialog(
                        onDismissRequest = { textSize = false },
                        title = { Heading(stringResource(R.string.text_size)) },
                        text = { TextSize(settings, changeSettings) },
                        confirmButton = { Quiet(stringResource(R.string.done), { textSize = false }) },
                    )
                }
                SelectionContainer {
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.space5)) {
                        HadithText(record, language, settings, spread)
                        RecordSource(record, language)
                    }
                }
                RecordLink(record, language)
                HadithActions(record, language, settings.showArabic, saved, changeSaved)
                if (saved.isSaved(record.id)) Note(record.id, saved, changeSaved)

                val translation = record.translation(language)
                val arabic = record.arabic.takeIf { record.showsArabic(language, settings.showArabic) }
                val sections = listOf(
                    Triple(R.string.explanation, arabic?.explanation, translation?.fields?.explanation),
                    Triple(R.string.benefits, arabic?.benefits, translation?.fields?.benefits),
                )
                for ((heading, ar, translated) in sections) {
                    if (listOfNotNull(ar, translated).none(DisplayText::hasContent)) continue
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.space3)) {
                        Heading(stringResource(heading))
                        SelectionContainer {
                            ReadingColumns(
                                spread, spacing = Spacing.space3,
                                arabic = ar?.takeIf(DisplayText::hasContent)?.let { text ->
                                    { ExplanationText(text, ContentLanguage.ar, settings, heading == R.string.benefits) }
                                },
                                translated = translated?.takeIf(DisplayText::hasContent)?.let { text ->
                                    { ExplanationText(text, translation?.language ?: language, settings, heading == R.string.benefits) }
                                },
                            )
                        }
                    }
                }
                if (topics.isNotEmpty()) {
                    Column {
                        Heading(stringResource(R.string.topics))
                        for (topic in topics) TopicRow(topic, language, onTopics)
                    }
                }
                ReadingSteps(canPrevious, canNext, onStep)
            }
        }
    }
}

@Composable
private fun supportsSpread(settings: Settings) =
    LocalDensity.current.fontScale < 1.6f && settings.textScale <= 1.25f

private fun HadithRecord?.hasTwoLanguages(language: ContentLanguage, settings: Settings) =
    settings.showArabic && this?.arabic != null && translation(language) != null

@Composable
private fun HadithText(record: HadithRecord, language: ContentLanguage, settings: Settings, spread: Boolean) {
    val arabic = record.arabic?.text?.takeIf {
        record.showsArabic(language, settings.showArabic) && DisplayText.hasContent(it)
    }
    val translation = record.translation(language)?.takeIf { DisplayText.hasContent(it.fields.text) }
    if (translation == null) NoTranslationNote(language)
    ReadingColumns(
        spread,
        arabic = arabic?.let { text -> { Source(text, ContentLanguage.ar, Type.hadithAr, settings.textScale) } },
        translated = translation?.let {
            {
                Column(verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    if (it.isFallback) {
                        Heading(stringResource(R.string.english_translation))
                        Label(stringResource(R.string.french_fallback), Type.caption, color = colors.inkMuted)
                    }
                    Source(it.fields.text, it.language, Type.hadith, settings.textScale)
                }
            }
        },
    )
}

@Composable
private fun ExplanationText(text: String, language: ContentLanguage, settings: Settings, benefits: Boolean) {
    val type = if (language == ContentLanguage.ar) Type.explanationAr else Type.explanation
    if (benefits) {
        Column(verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
            for (line in DisplayText.benefitLines(text)) {
                Row(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                    Label("•", color = colors.inkMuted)
                    Source(line, language, type, settings.textScale, modifier = Modifier.weight(1f))
                }
            }
        }
    } else Source(text, language, type, settings.textScale)
}

@Composable
private fun ReadingColumns(
    allowsSpread: Boolean,
    spacing: Dp = Spacing.space5,
    arabic: (@Composable () -> Unit)?,
    translated: (@Composable () -> Unit)?,
) {
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        if (allowsSpread && arabic != null && translated != null && maxWidth >= ReadingMeasure.minimumPassage * 2 + spacing) {
            Row(horizontalArrangement = Arrangement.spacedBy(spacing)) {
                Box(Modifier.weight(1f)) { arabic() }
                Box(Modifier.weight(1f)) { translated() }
            }
        } else {
            Column(Modifier.widthIn(max = ReadingMeasure.single), verticalArrangement = Arrangement.spacedBy(spacing)) {
                arabic?.invoke()
                translated?.invoke()
            }
        }
    }
}

@Composable
private fun RecordSource(record: HadithRecord, language: ContentLanguage) {
    val translation = record.translation(language)
    (translation?.fields ?: record.arabic)?.let { SourceLine(it.grade, it.takhrij, translation?.language ?: ContentLanguage.ar) }
}

@Composable
private fun RecordLink(record: HadithRecord, language: ContentLanguage) {
    val context = LocalContext.current
    record.link(language)?.let { url -> Link { openExternal(context, url) } }
}

@Composable
internal fun loadRecord(db: HadithDatabase, id: Int?) = produceState<HadithRecord?>(null, db, id) {
    value = withContext(Dispatchers.IO) { id?.let(db::hadith) }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ReadingSteps(previous: Boolean, next: Boolean, step: (Int) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
        if (previous) OutlinedButton({ step(-1) }) { Label(stringResource(R.string.previous), Type.label, color = colors.lapis) }
        if (next) OutlinedButton({ step(1) }) { Label(stringResource(R.string.next_hadith), Type.label, color = colors.lapis) }
    }
}

@Composable
internal fun NoTranslationNote(language: ContentLanguage) {
    if (language != ContentLanguage.ar) {
        Label(stringResource(R.string.the_source_has_no_translation_of_this_hadith_yet), Type.caption, color = colors.inkMuted)
    }
}
