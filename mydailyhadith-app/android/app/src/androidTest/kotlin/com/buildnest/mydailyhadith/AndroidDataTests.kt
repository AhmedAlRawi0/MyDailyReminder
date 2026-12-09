package com.buildnest.mydailyhadith

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.test.platform.app.InstrumentationRegistry
import com.buildnest.mydailyhadith.core.ContentLanguage
import com.buildnest.mydailyhadith.core.HadithFields
import com.buildnest.mydailyhadith.core.QuranAyahSearch
import com.buildnest.mydailyhadith.core.QuranEdition
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.decodeFromStream
import com.buildnest.mydailyhadith.core.SearchQuery
import com.buildnest.mydailyhadith.core.SavedLibrary
import com.buildnest.mydailyhadith.core.Settings
import com.buildnest.mydailyhadith.share.ShareCard
import com.buildnest.mydailyhadith.core.TextNormalizer
import com.buildnest.mydailyhadith.daily.WidgetData
import com.buildnest.mydailyhadith.daily.renderWidget
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.QuranProgress
import com.buildnest.mydailyhadith.data.QuranVectorPage
import com.buildnest.mydailyhadith.data.SearchFilters
import com.buildnest.mydailyhadith.data.localJson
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

    @Test fun theFullQuranAndLayoutAreBundled() {
        val quran = AppRepository.get(context).quran
        val edition = quran.edition
        assertEquals(114, edition.chapters.size)
        assertEquals(6236, edition.ayahs.size)
        assertEquals(30, edition.juzs.size)
        assertEquals(60, edition.hizbs.size)
        assertEquals(edition.juzs, edition.hizbs.filterIndexed { index, _ -> index % 2 == 0 })
        assertEquals(695, edition.hizbs[11])
        assertEquals(111, edition.pageAt(edition.hizbs[11]))
        assertEquals(604, edition.pages.size)
        assertEquals(7, edition.pages[1])
        assertEquals(null, edition.ayahs[edition.chapters[8].start].bismillah)
        assertNotNull(edition.ayahs[edition.chapters[1].start].bismillah)
        assertEquals(edition.ayahs.indices.toList(), edition.pages.indices.flatMap(edition::ayahsOn))
        assertEquals(listOf(8, 8) + List(602) { 15 }, edition.layout.map { it.size })
        assertEquals(3, edition.layout[603].count { it.kind == QuranEdition.Line.Kind.surah })
        assertTrue(edition.layout[186].none { it.kind == QuranEdition.Line.Kind.bismillah })
        context.assets.open("MadaniLayout-NOTICE.txt").close()
    }

    @Test fun liveLinesReconstructEveryTanzilAyah() {
        val edition = AppRepository.get(context).quran.edition
        val reconstructed = List(edition.ayahs.size) { StringBuilder() }
        var fallbackCount = 0
        for ((page, lines) in edition.layout.withIndex()) {
            val runs = lines.flatMap { it.runs }
            assertEquals(edition.ayahsOn(page).toList(), runs.filter { it.endsAyah }.map { it.ayah })
            for (run in runs) {
                assertEquals(run.start, reconstructed[run.ayah].length)
                reconstructed[run.ayah].append(edition.text(run))
            }
            fallbackCount += lines.sumOf { line -> edition.pieces(line).count { it.needsFallback } }
        }
        assertEquals(edition.ayahs.map { it.text }, reconstructed.map { it.toString() })
        assertEquals(2, fallbackCount)
    }

    @Test fun everyPrintedPageHasItsOwnVerifiedAyahRegions() {
        val source = AppRepository.get(context).quran
        val edition = source.edition
        for (page in edition.pages.indices) {
            val leaf = source.vectors.page(page)
            assertTrue(leaf.paths.all { !it.isEmpty })
            assertEquals(edition.ayahsOn(page).toSet(), leaf.regions.map { it.ayah }.toSet())
            assertTrue(leaf.regions.all {
                it.bounds.left >= 0 && it.bounds.top >= 0 &&
                    it.bounds.right <= QuranVectorPage.WIDTH && it.bounds.bottom <= QuranVectorPage.HEIGHT
            })
            assertEquals(null, leaf.ayahAt(Offset(-100f, -100f)))
        }
        val pageThree = source.vectors.page(2)
        val region = pageThree.regions.first { edition.ayahs[it.ayah].number == 7 }
        assertEquals(region.ayah, pageThree.ayahAt(region.bounds.center))
    }

    @Test fun ayahSearchFindsTheSameSourceFromTextOrReference() {
        val search = QuranAyahSearch(AppRepository.get(context).quran.edition)
        for (query in listOf("2:7", "٢:٧", "۲:۷")) {
            assertEquals(listOf(13), search.matches(query))
        }
        assertTrue(13 in search.matches("ختم الله على قلوبهم"))
        assertTrue(search.matches("2:999").isEmpty())
        assertTrue(search.matches(" ").isEmpty())
    }

    @Test fun theSavedAyahSurvivesTheOldReadingViewSettings() {
        val progress = localJson.decodeFromString<QuranProgress>(
            """{"position":36,"printed":false,"textScale":1.6}""",
        )
        assertEquals(36, progress.position)
        assertEquals(Settings.Appearance.system, progress.appearance)
    }

    @Serializable
    private data class Export(val hadiths: List<SourceRecord>)

    @Serializable
    private data class SourceRecord(val id: Int, val ar: HadithFields, val en: HadithFields?, val fr: HadithFields?)

    private val sourceJson = Json { ignoreUnknownKeys = true }

    @OptIn(ExperimentalSerializationApi::class)
    @Test fun everyRecordMatchesTheSource() {
        val database = AppRepository.get(context).database
        val source = InstrumentationRegistry.getInstrumentation().context.assets.open("hadiths.json").use {
            sourceJson.decodeFromStream<Export>(it).hadiths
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

    @Test fun translatedOnlyFiltersSearchAndTopicCounts() {
        val database = AppRepository.get(context).database
        val topic = database.topics.single { it.id == 5 }
        for ((language, count) in mapOf(ContentLanguage.en to 751, ContentLanguage.fr to 527, ContentLanguage.ar to 1022)) {
            val requiring = Settings().requiredTranslation(language)
            val matches = database.translationMatches(database.topicIds(topic.id), requiring)
            assertEquals(count, matches.ids.size)
            assertEquals(count, topic.count(requiring))
            assertEquals(1022 - count, matches.hiddenCount)

            val arabicOnly = database.search(SearchQuery.parse("3057"), language, SearchFilters())
            val englishOnly = database.search(SearchQuery.parse("1751"), language, SearchFilters())
            val arabicMatch = database.translationMatches(arabicOnly, requiring)
            val englishMatch = database.translationMatches(englishOnly, requiring)
            assertEquals(if (language == ContentLanguage.ar) listOf(3057) else emptyList<Int>(), arabicMatch.ids)
            assertEquals(if (language == ContentLanguage.ar) 0 else 1, arabicMatch.hiddenCount)
            assertEquals(if (language == ContentLanguage.fr) emptyList<Int>() else listOf(1751), englishMatch.ids)
            assertEquals(if (language == ContentLanguage.fr) 1 else 0, englishMatch.hiddenCount)
            assertEquals(listOf(3057), database.translationMatches(arabicOnly, null).ids)
            val title = checkNotNull(database.hadith(3057)?.arabic?.title)
            val textHits = database.search(SearchQuery.parse(title), language, SearchFilters())
            assertTrue(3057 in textHits)
            assertEquals(language == ContentLanguage.ar, 3057 in database.translationMatches(textHits, requiring).ids)
        }
    }

    @Test fun arabicOnlyHadithCanBeOpenedSavedCopiedAndShared() {
        val database = AppRepository.get(context).database
        val saved = SavedLibrary().toggle(3057)
        for (language in ContentLanguage.entries) for (translatedOnly in listOf(true, false)) {
            val settings = Settings(showArabic = false, translatedHadithsOnly = translatedOnly)
            assertTrue(saved.isSaved(3057))
            val record = checkNotNull(database.hadith(3057))
            val arabic = checkNotNull(record.arabic)
            assertTrue(record.showsArabic(language, settings.showArabic))
            assertTrue(3057 !in database.dailyOrder(language))
            val copy = record.reference(language)
            assertTrue(copy.startsWith(arabic.text + "\n\n"))
            assertTrue(copy.endsWith(checkNotNull(arabic.link)))
            assertNotNull(ShareCard.fitting(context, record, language, settings.showArabic))
        }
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
