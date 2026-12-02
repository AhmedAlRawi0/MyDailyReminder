package com.buildnest.mydailyhadith

import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.HadithFields
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.decodeFromStream
import com.buildnest.mydailyhadith.core.SearchQuery
import com.buildnest.mydailyhadith.core.TextNormalizer
import com.buildnest.mydailyhadith.daily.WidgetData
import com.buildnest.mydailyhadith.daily.renderWidget
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.SearchFilters
import com.buildnest.mydailyhadith.ui.Palettes
import com.buildnest.mydailyhadith.ui.localizedDate
import java.time.LocalDate
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AndroidDataTests {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    @Serializable
    private data class Export(val hadiths: List<SourceRecord>)

    @Serializable
    private data class SourceRecord(val id: Int, val ar: HadithFields, val en: HadithFields?, val fr: HadithFields?)

    @OptIn(ExperimentalSerializationApi::class)
    @Test fun everyRecordMatchesTheSource() {
        val database = AppRepository.get(context).database
        val source = InstrumentationRegistry.getInstrumentation().context.assets.open("hadiths.json").use {
            Json { ignoreUnknownKeys = true }.decodeFromStream<Export>(it).hadiths
        }
        assertEquals(3582, source.size)
        assertEquals(source.map { it.id }, database.allIDs())
        for (record in source) {
            val expected = mapOf(ContentLanguage.ar to record.ar, ContentLanguage.en to record.en, ContentLanguage.fr to record.fr)
                .mapNotNull { (language, fields) -> fields?.let { language to it } }.toMap()
            assertEquals("hadith ${record.id}", expected, database.hadith(record.id)?.fields)
        }
        assertTrue(database.dailyOrder(ContentLanguage.ar).all(source.filter { it.en != null }.map { it.id }.toSet()::contains))
    }

    @Test fun platformFtsQueriesKeepEnglishAndFrenchRows() {
        val database = AppRepository.get(context).database
        val english = database.search(SearchQuery.parse("mercy"), ContentLanguage.en, SearchFilters())
        val french = database.search(SearchQuery.parse("miséricorde"), ContentLanguage.fr, SearchFilters())
        // Counts from the shared database using integer FTS language codes 1 and 2.
        assertEquals(242, english.size)
        assertEquals(186, french.size)
        val citations = database.search(SearchQuery.parse("١٧٥١"), ContentLanguage.fr, SearchFilters())
        assertEquals(1751, citations.first())
        assertTrue(database.hadith(1751)?.translation(ContentLanguage.fr)?.isFallback == true)
    }

    @Test fun saudiDateUsesItsHijriCalendarWithoutChangingTheDailyDate() {
        val date = LocalDate.of(2026, 12, 1)
        assertEquals("December 1, 2026", localizedDate(date, Locale.US))
        val saudiDate = localizedDate(date, Locale.forLanguageTag("ar-SA"))
        assertTrue(TextNormalizer.normalize(saudiDate).split(' ').contains("1448"))
    }

    @Test fun widgetRendersSourceTitlesAtMinimumLayoutSizes() {
        val data = WidgetData.get(context)
        val sizes = listOf(DpSize(144.dp, 90.dp), DpSize(228.dp, 120.dp), DpSize(228.dp, 260.dp))
        for (day in listOf(-31, 0, 100)) {
            for (language in ContentLanguage.entries) {
                for (size in sizes) {
                    val rendered = renderWidget(context, data, language, day, Palettes.day, size)
                    assertNotNull("$language $size day $day", rendered)
                    val result = checkNotNull(rendered)
                    val record = data.records.getValue(result.id).getValue(language)
                    assertTrue(result.description.contains(record.title))
                    result.bitmap.recycle()
                }
            }
        }
    }
}
