package com.buildnest.mydailyhadith.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class QuranPagingTest {
    @Test fun everyMadaniPageBelongsToExactlyOneGroup() {
        val spread = QuranPaging(pageCount = 604, spreads = true)
        assertEquals(302, spread.count)
        assertEquals(0..1, spread.pagesIn(0))
        assertEquals(2..3, spread.pagesIn(1))
        assertEquals(602..603, spread.pagesIn(spread.count - 1))
        for (spreads in listOf(true, false)) {
            val paging = QuranPaging(pageCount = 604, spreads = spreads)
            assertEquals((0..<604).toList(), (0..<paging.count).flatMap(paging::pagesIn))
            for (page in 0..<604) assertTrue(page in paging.pagesIn(paging.groupFor(page)))
        }
    }
}
