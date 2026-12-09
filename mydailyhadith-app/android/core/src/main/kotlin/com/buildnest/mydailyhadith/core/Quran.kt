package com.buildnest.mydailyhadith.core

import kotlinx.serialization.Serializable

/** Reading coordinates in the bundled Hafs edition. Positions are zero-based ayah offsets. */
@Serializable
data class QuranEdition(
    val ayahs: List<Ayah>,
    val chapters: List<Chapter>,
    val pages: List<Int>,
    val juzs: List<Int>,
    val hizbs: List<Int>,
    val layout: List<List<Line>>,
) {
    @Serializable
    data class Ayah(val chapter: Int, val number: Int, val text: String, val bismillah: String? = null)

    @Serializable
    data class Chapter(val number: Int, val arabic: String, val transliteration: String, val start: Int)

    @Serializable
    data class Run(val ayah: Int, val start: Int, val end: Int, val endsAyah: Boolean)

    @Serializable
    data class Line(
        val kind: Kind, val value: Int? = null, val runs: List<Run> = emptyList(), val centered: Boolean = false,
    ) {
        @Serializable
        enum class Kind { text, surah, bismillah }
    }

    data class Piece(val text: String, val marker: Boolean = false) {
        val isPause get() = text.singleOrNull()?.let { it in '\u06D6'..'\u06DC' } == true
        val needsFallback get() = '\u06EA' in text || '\u06EB' in text
    }

    fun text(run: Run) = ayahs[run.ayah].text.substring(run.start, run.end)

    fun pieces(line: Line): List<Piece> = when (line.kind) {
        Line.Kind.surah -> listOfNotNull(line.value?.let { Piece(chapters[it - 1].arabic) })
        Line.Kind.bismillah -> listOfNotNull(line.value?.let { ayahs[it].bismillah }?.let { Piece(it) })
        Line.Kind.text -> buildList {
            line.runs.forEachIndexed { index, run ->
                text(run).split(' ').forEachIndexed { part, word ->
                    if (part > 0) add(Piece(" "))
                    add(Piece(word))
                }
                if (run.endsAyah) {
                    add(Piece(" "))
                    add(Piece("۝" + arabicNumber(ayahs[run.ayah].number), marker = true))
                    if (index + 1 < line.runs.size) add(Piece(" "))
                }
            }
        }
    }

    companion object {
        fun arabicNumber(number: Int) = number.toString().map { '٠' + it.digitToInt() }.joinToString("")
    }

    fun pageAt(position: Int) = pages.indexOfLast { it <= position }.coerceAtLeast(0)
    fun ayahsOn(page: Int) = pages[page] until (pages.getOrNull(page + 1) ?: ayahs.size)
}

/** The search index stores folded text separately from the edition's verbatim display text. */
class QuranAyahSearch(edition: QuranEdition) {
    private val text = edition.ayahs.map { TextNormalizer.normalize(it.text) }
    private val references = edition.ayahs.mapIndexed { index, ayah -> "${ayah.chapter} ${ayah.number}" to index }.toMap()

    fun matches(query: String): List<Int> {
        val term = TextNormalizer.normalize(query)
        if (term.isEmpty()) return emptyList()
        if (':' in query) return listOfNotNull(references[term])
        return text.indices.filter { term in text[it] }
    }
}

data class QuranPaging(val pageCount: Int, val spreads: Boolean) {
    val count get() = if (spreads) (pageCount + 1) / 2 else pageCount

    fun groupFor(page: Int) = if (spreads) page / 2 else page

    /** Al-Fatihah and the opening of Al-Baqarah face each other in the Madani edition. */
    fun pagesIn(group: Int): IntRange {
        val size = if (spreads) 2 else 1
        val first = group * size
        return first until minOf(pageCount, first + size)
    }
}
