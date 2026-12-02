package com.buildnest.mydailyhadith.core

import java.time.LocalDate

object DailyOrder {
    private val epoch = LocalDate.of(2027, 1, 1).toEpochDay()
    const val baseSeed = 20270101uL

    fun dayNumber(date: LocalDate) = (date.toEpochDay() - epoch).toInt()
    fun index(dayNumber: Int, count: Int) = if (count > 0) Math.floorMod(dayNumber, count) else null

    fun shuffled(ids: List<Int>, seed: ULong): List<Int> {
        val order = ids.toMutableList()
        val random = SplitMix64(seed)
        for (i in order.lastIndex downTo 1) {
            val j = (random.next() % (i + 1).toULong()).toInt()
            val saved = order[i]
            order[i] = order[j]
            order[j] = saved
        }
        return order
    }

    fun updated(existing: List<Int>, pool: Set<Int>): List<Int> {
        val kept = existing.filter(pool::contains)
        return kept + shuffled((pool - kept.toSet()).sorted(), baseSeed + kept.size.toULong())
    }
}

class SplitMix64(seed: ULong) {
    private var state = seed

    fun next(): ULong {
        state += 0x9E3779B97F4A7C15uL
        var result = state
        result = (result xor (result shr 30)) * 0xBF58476D1CE4E5B9uL
        result = (result xor (result shr 27)) * 0x94D049BB133111EBuL
        return result xor (result shr 31)
    }
}

class DailyPick(order: List<Int>, available: (Int) -> Boolean) {
    val order = order.filter(available)
    fun hadithId(dayNumber: Int) = DailyOrder.index(dayNumber, order.size)?.let(order::get)
}

class WidgetPick(private val daily: DailyPick, private val fitting: List<Int>) {
    private val fittingSet = fitting.toSet()

    fun hadithId(dayNumber: Int): Int? =
        daily.hadithId(dayNumber)?.takeIf(fittingSet::contains)
            ?: DailyOrder.index(dayNumber, fitting.size)?.let(fitting::get)
}

object ReminderText {
    const val maxBodyLength = 110
    fun body(title: String) = title.takeIf { DisplayText.hasContent(it) && it.scalarCount() <= maxBodyLength }
}
