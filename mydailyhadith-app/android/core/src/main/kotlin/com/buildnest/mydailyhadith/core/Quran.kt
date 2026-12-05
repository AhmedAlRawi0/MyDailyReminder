package com.buildnest.mydailyhadith.core

import kotlinx.serialization.Serializable

/** Reading coordinates in the bundled Hafs edition. Positions are zero-based ayah offsets. */
@Serializable
data class QuranEdition(
    val ayahs: List<Ayah>,
    val chapters: List<Chapter>,
    val pages: List<Int>,
    val juzs: List<Int>,
) {
    @Serializable
    data class Ayah(val chapter: Int, val number: Int, val text: String, val bismillah: String? = null)

    @Serializable
    data class Chapter(val number: Int, val arabic: String, val transliteration: String, val start: Int)

    fun pageAt(position: Int) = pages.indexOfLast { it <= position }.coerceAtLeast(0)
    fun ayahsOn(page: Int) = pages[page] until (pages.getOrNull(page + 1) ?: ayahs.size)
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
