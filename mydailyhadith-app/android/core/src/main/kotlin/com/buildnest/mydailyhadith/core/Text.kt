package com.buildnest.mydailyhadith.core

import java.text.Normalizer
import java.util.Locale

internal fun String.scalarCount() = codePointCount(0, length)

private fun isMark(point: Int) = when (Character.getType(point)) {
    Character.NON_SPACING_MARK.toInt(), Character.COMBINING_SPACING_MARK.toInt(),
    Character.ENCLOSING_MARK.toInt() -> true
    else -> false
}

private fun isWord(point: Int) = Character.isLetter(point) || when (Character.getType(point)) {
    Character.DECIMAL_DIGIT_NUMBER.toInt(), Character.LETTER_NUMBER.toInt(),
    Character.OTHER_NUMBER.toInt() -> true
    else -> false
}

object TextNormalizer {
    fun normalize(text: String): String {
        val compatible = Normalizer.normalize(text, Normalizer.Form.NFKC).lowercase(Locale.ROOT)
        val prepared = Normalizer.normalize(compatible, Normalizer.Form.NFD)
        return buildString {
            var pendingSpace = false
            for (point in prepared.codePoints().toArray()) {
                val folded = when (point) {
                    0x0640, 0x06E5, 0x06E6 -> continue
                    0x0671 -> 0x0627
                    0x0629 -> 0x0647
                    0x0649 -> 0x064A
                    in 0x0660..0x0669 -> '0'.code + point - 0x0660
                    in 0x06F0..0x06F9 -> '0'.code + point - 0x06F0
                    else -> if (isMark(point)) continue else point
                }
                if (isWord(folded)) {
                    if (pendingSpace && isNotEmpty()) append(' ')
                    pendingSpace = false
                    appendCodePoint(folded)
                } else {
                    pendingSpace = true
                }
            }
        }
    }
}

object DisplayText {
    fun hasContent(text: String) = text.any { it !in " \t\n\r\u00A0" }

    fun unwrapped(field: String): String {
        if (field.length < 2 || field.first() != '[' || field.last() != ']') return field
        var depth = 0
        for (i in 1 until field.lastIndex) {
            when (field[i]) {
                '[' -> depth++
                ']' -> if (--depth < 0) return field
            }
        }
        return if (depth == 0) field.substring(1, field.lastIndex) else field
    }

    fun isLongGrade(grade: String): Boolean {
        val shown = unwrapped(grade)
        return '\n' in shown || shown.scalarCount() > 40
    }

    fun benefitLines(text: String) = text.split('\n').filter(::hasContent)
}

data class TranslationMatches(val ids: List<Int>, val hiddenCount: Int) {
    companion object {
        fun filter(ordered: List<Int>, available: Set<Int>?): TranslationMatches {
            val ids = if (available == null) ordered else ordered.filter(available::contains)
            return TranslationMatches(ids, ordered.size - ids.size)
        }
    }
}

data class SearchQuery(val terms: List<Term>, val prefixLast: Boolean, val hadithNumber: Int?) {
    sealed interface Term {
        data class Word(val word: String) : Term
        data class Phrase(val words: List<String>) : Term
    }

    val isEmpty get() = terms.isEmpty()

    fun matchExpression(column: String? = null): String? {
        if (isEmpty) return null
        val qualifier = column?.let { "$it:" }.orEmpty()
        return buildList {
            for ((index, term) in terms.withIndex()) {
                when (term) {
                    is Term.Word -> {
                        val star = if (prefixLast && index == terms.lastIndex) "*" else ""
                        add(qualifier + term.word + star)
                    }
                    is Term.Phrase -> {
                        add("\"" + term.words.joinToString(" ") + "\"")
                        // FTS4 standard syntax cannot restrict a whole phrase to a column.
                        if (column != null) addAll(term.words.map { qualifier + it })
                    }
                }
            }
        }.joinToString(" ")
    }

    companion object {
        private val quotes = setOf('"', '“', '”', '«', '»')

        internal fun words(text: String) = TextNormalizer.normalize(text).split(' ').filter(String::isNotEmpty)

        fun parse(raw: String): SearchQuery {
            val terms = buildList {
                var inside = false
                var start = 0
                for ((index, char) in raw.withIndex()) {
                    if (char !in quotes) continue
                    val segment = words(raw.substring(start, index))
                    if (inside && segment.size > 1) add(Term.Phrase(segment))
                    else addAll(segment.map(Term::Word))
                    inside = !inside
                    start = index + 1
                }
                addAll(words(raw.substring(start)).map(Term::Word))
            }
            val number = words(raw).singleOrNull()
                ?.takeIf { it.length <= 9 && it.all { c -> c in '0'..'9' } }
                ?.toIntOrNull()
            val last = terms.lastOrNull() as? Term.Word
            return SearchQuery(terms, last != null && last.word.scalarCount() >= 2, number)
        }
    }
}

object Highlighter {
    /** Ranges count Unicode code points. Consumers convert them to UTF-16 when styling. */
    fun ranges(text: String, query: SearchQuery): List<IntRange> {
        val exact = mutableSetOf<String>()
        var prefix: String? = null
        for ((index, term) in query.terms.withIndex()) {
            when (term) {
                is SearchQuery.Term.Phrase -> exact.addAll(term.words)
                is SearchQuery.Term.Word -> {
                    if (index == query.terms.lastIndex && query.prefixLast) prefix = term.word
                    else exact.add(term.word)
                }
            }
        }
        if (exact.isEmpty() && prefix == null) return emptyList()

        val points = text.codePoints().toArray()
        return buildList {
            var start = -1
            for (i in 0..points.size) {
                if (i < points.size && (isWord(points[i]) || isMark(points[i]) || points[i] == 0x0640)) {
                    if (start < 0) start = i
                } else if (start >= 0) {
                    val words = SearchQuery.words(String(points, start, i - start))
                    if (words.any { it in exact || prefix?.let(it::startsWith) == true }) add(start until i)
                    start = -1
                }
            }
        }
    }
}

object SearchRanking {
    fun ordered(ranks: Map<Int, Int>, dailyPosition: Map<Int, Int>) =
        ranks.keys.sortedWith(compareBy({ ranks.getValue(it) }, { dailyPosition[it] ?: Int.MAX_VALUE }, { it }))
}
