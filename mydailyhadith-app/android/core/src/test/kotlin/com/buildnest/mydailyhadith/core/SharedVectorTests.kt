package com.buildnest.mydailyhadith.core

import java.io.File
import java.time.LocalDate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.serialization.json.*

class SharedVectorTests {
    private val vectors = Json.parseToJsonElement(
        File(System.getProperty("mdh.repoRoot"), "tests/vectors/core.json").readText(),
    ).jsonObject

    private fun rows(key: String) = vectors.getValue(key).jsonArray.map { it.jsonObject }
    private fun JsonObject.field(key: String) = getValue(key)
    private fun JsonObject.text(key: String) = field(key).jsonPrimitive.content
    private fun JsonObject.optionalText(key: String) = field(key).jsonPrimitive.contentOrNull
    private fun JsonObject.number(key: String) = field(key).jsonPrimitive.int
    private fun JsonObject.numbers(key: String) = field(key).jsonArray.map { it.jsonPrimitive.int }
    private fun JsonObject.strings(key: String) = field(key).jsonArray.map { it.jsonPrimitive.content }
    private fun JsonObject.flag(key: String) = field(key).jsonPrimitive.boolean

    @Test fun normalize() = rows("normalize").forEach { assertEquals(it.text("out"), TextNormalizer.normalize(it.text("in"))) }
    @Test fun days() = rows("dayNumber").forEach {
        assertEquals(it.number("day"), DailyOrder.dayNumber(LocalDate.parse(it.text("date"))))
    }
    @Test fun dailyIndex() {
        rows("dailyIndex").forEach { assertEquals(it.number("index"), DailyOrder.index(it.number("day"), it.number("count"))) }
        assertNull(DailyOrder.index(5, 0))
    }
    @Test fun shuffle() = rows("shuffle").forEach {
        assertEquals(it.numbers("out"), DailyOrder.shuffled(it.numbers("in"), it.text("seed").toULong()))
    }
    @Test fun updatedOrder() = rows("updatedOrder").forEach {
        assertEquals(it.numbers("out"), DailyOrder.updated(it.numbers("existing"), it.numbers("pool").toSet()))
    }
    @Test fun splitmix() = rows("splitmix64").forEach {
        val random = SplitMix64(it.text("seed").toULong())
        assertEquals(it.strings("first"), it.strings("first").map { random.next().toString() })
    }
    @Test fun collections() = rows("collections").forEach {
        assertEquals(it.strings("out"), HadithCollection.detect(it.text("takhrij_ar")).map(HadithCollection::name))
    }
    @Test fun unwrapped() = rows("unwrapped").forEach {
        assertEquals(it.text("out"), DisplayText.unwrapped(it.text("in")))
    }
    @Test fun longGrade() = rows("isLongGrade").forEach {
        assertEquals(it.flag("out"), DisplayText.isLongGrade(it.text("in")))
    }
    @Test fun benefitLines() = rows("benefitLines").forEach {
        assertEquals(it.strings("out"), DisplayText.benefitLines(it.text("in")))
    }
    @Test fun hasContent() = rows("hasContent").forEach {
        assertEquals(it.flag("out"), DisplayText.hasContent(it.text("in")))
    }
    @Test fun reminderBody() = rows("reminderBody").forEach {
        assertEquals(it.optionalText("out"), ReminderText.body(it.text("in")))
    }
    @Test fun dailyPick() = picks("dailyPick") { daily, _ -> daily::hadithId }
    @Test fun widgetPick() = picks("widgetPick") { daily, vector -> WidgetPick(daily, vector.numbers("fitting"))::hadithId }

    private fun picks(key: String, picker: (DailyPick, JsonObject) -> (Int) -> Int?) {
        val v = vectors.field(key).jsonObject
        val all = picker(DailyPick(v.numbers("order")) { true }, v)
        val available = picker(DailyPick(v.numbers("order"), v.numbers("available").toSet()::contains), v)
        for (entry in v.field("cases").jsonArray.map { it.jsonObject }) {
            val day = entry.number("day")
            assertEquals(entry.field("all").jsonPrimitive.intOrNull, all(day))
            assertEquals(entry.field("available").jsonPrimitive.intOrNull, available(day))
        }
    }

    @Test fun queries() = rows("searchQuery").forEach { v ->
        val out = v.field("out").jsonObject
        val query = SearchQuery.parse(v.text("in"))
        val terms = out.field("terms").jsonArray.map {
            val (kind, value) = it.jsonArray
            when (kind.jsonPrimitive.content) {
                "word" -> SearchQuery.Term.Word(value.jsonPrimitive.content)
                "phrase" -> SearchQuery.Term.Phrase(value.jsonArray.map { word -> word.jsonPrimitive.content })
                else -> error("Unknown term: $kind")
            }
        }
        assertEquals(terms, query.terms)
        assertEquals(out.flag("prefixLast"), query.prefixLast)
        assertEquals(out.field("number").jsonPrimitive.intOrNull, query.hadithNumber)
        assertEquals(v.optionalText("match"), query.matchExpression())
        assertEquals(v.optionalText("matchTitle"), query.matchExpression("title"))
    }

    @Test fun highlights() = rows("highlight").forEach {
        val actual = Highlighter.ranges(it.text("text"), SearchQuery.parse(it.text("query")))
        val expected = it.field("ranges").jsonArray.map { range -> range.jsonArray.map { end -> end.jsonPrimitive.int } }
        assertEquals(expected, actual.map { range -> listOf(range.first, range.last + 1) })
    }

    @Test fun ranking() = rows("rankOrder").forEach { v ->
        fun map(key: String) = v.field(key).jsonObject.entries.associate { it.key.toInt() to it.value.jsonPrimitive.int }
        assertEquals(v.numbers("out"), SearchRanking.ordered(map("ranks"), map("dailyPosition")))
    }

    @Test fun translationFilter() = rows("translationFilter").forEach { v ->
        val language = ContentLanguage.valueOf(v.text("language"))
        val settings = Json.decodeFromJsonElement<Settings>(v.field("settings"))
        assertEquals(v.optionalText("required"), settings.normalized().requiredTranslation(language)?.name)
        val available = v.field("available").takeUnless { it == JsonNull }?.jsonArray?.map { it.jsonPrimitive.int }
        val matches = TranslationMatches.filter(v.numbers("ranked"), available?.toSet())
        assertEquals(v.numbers("out"), matches.ids)
        assertEquals(v.number("hiddenCount"), matches.hiddenCount)
    }

    @Test fun arabicOnlyDisplay() {
        val example = vectors.field("arabicOnly").jsonObject
        val source = example.field("record").jsonObject
        val arabic = Json.decodeFromString<HadithFields>(source.field("ar").toString())
        val record = HadithRecord(source.field("id").jsonPrimitive.int, mapOf(ContentLanguage.ar to arabic))
        for (language in ContentLanguage.entries) {
            assertEquals(null, record.translation(language))
            assertEquals(true, record.showsArabic(language, preference = false))
            assertEquals(arabic.link, record.link(language))
            assertEquals(example.text("copy"), record.reference(language))
        }
    }

    @Test fun reference() = rows("referenceCopy").forEach {
        assertEquals(it.text("out"), ReferenceText.copy(
            it.optionalText("arabic"), it.optionalText("translation"), it.text("grade"), it.text("takhrij"),
            it.optionalText("link"),
        ))
    }
}
