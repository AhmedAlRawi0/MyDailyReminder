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
    key(id) {
        Page {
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
                            HadithText(record, language, settings)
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
            Page {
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
                        HadithText(record, language, settings)
                        RecordSource(record, language)
                    }
                }
                RecordLink(record, language)
                HadithActions(record, language, settings.showArabic, saved, changeSaved)
                if (saved.isSaved(record.id)) Note(record.id, saved, changeSaved)

                val translation = record.translation(language)
                val arabic = record.arabic.takeIf { settings.showArabic || language == ContentLanguage.ar }
                val sections = listOf(
                    Triple(R.string.explanation, arabic?.explanation, translation?.fields?.explanation),
                    Triple(R.string.benefits, arabic?.benefits, translation?.fields?.benefits),
                )
                for ((heading, ar, translated) in sections) {
                    if (listOfNotNull(ar, translated).none(DisplayText::hasContent)) continue
                    Column(verticalArrangement = Arrangement.spacedBy(Spacing.space3)) {
                        Heading(stringResource(heading))
                        SelectionContainer {
                            Column(verticalArrangement = Arrangement.spacedBy(Spacing.space3)) {
                                for ((text, lang) in listOf(ar to ContentLanguage.ar, translated to (translation?.language ?: language))) {
                                    if (text == null || !DisplayText.hasContent(text)) continue
                                    val type = if (lang == ContentLanguage.ar) Type.explanationAr else Type.explanation
                                    if (heading == R.string.benefits) {
                                        DisplayText.benefitLines(text).forEach { line ->
                                            Row(horizontalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                                                Label("•", color = colors.inkMuted)
                                                Source(line, lang, type, settings.textScale, modifier = Modifier.weight(1f))
                                            }
                                        }
                                    } else Source(text, lang, type, settings.textScale)
                                }
                            }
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
private fun HadithText(record: HadithRecord, language: ContentLanguage, settings: Settings) {
    if (settings.showArabic || language == ContentLanguage.ar) {
        record.arabic?.text?.takeIf(DisplayText::hasContent)?.let {
            Source(it, ContentLanguage.ar, Type.hadithAr, settings.textScale)
        }
    }
    record.translation(language)?.let { translation ->
        if (DisplayText.hasContent(translation.fields.text)) {
            Column(verticalArrangement = Arrangement.spacedBy(Spacing.space2)) {
                if (translation.isFallback) {
                    Heading(stringResource(R.string.english_translation))
                    Label(stringResource(R.string.french_fallback), Type.caption, color = colors.inkMuted)
                }
                Source(translation.fields.text, translation.language, Type.hadith, settings.textScale)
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
