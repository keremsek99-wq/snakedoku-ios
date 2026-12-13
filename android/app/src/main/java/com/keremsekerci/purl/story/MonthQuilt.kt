package com.keremsekerci.purl.story

import com.keremsekerci.purl.core.DailyResult
import com.keremsekerci.purl.core.PurlTime
import java.time.Instant
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId

/** One calendar month of daily patches, laid out Monday-first. */
data class MonthQuilt(val year: Int, val month: Int) {
    val id: String get() = "%04d-%02d".format(year, month.coerceIn(1, 12))

    init {
        require(month in 1..12)
    }

    fun dayCount(): Int = YearMonth.of(year, month).lengthOfMonth()

    /** Empty slots before day 1 when weeks start on Monday. */
    fun leadingBlanks(): Int {
        val first = LocalDate.of(year, month, 1)
        return (first.dayOfWeek.value + 6) % 7
    }

    fun key(day: Int): String = "%04d-%02d-%02d".format(year, month, day)

    fun stitched(results: Map<String, DailyResult>): Int =
        results.keys.count { it.startsWith("$id-") }

    companion object {
        fun fromDayKey(key: String): MonthQuilt? {
            val parts = key.split("-").mapNotNull { it.toIntOrNull() }
            if (parts.size != 3) return null
            if (parts[1] !in 1..12) return null
            return MonthQuilt(parts[0], parts[1])
        }

        fun fromInstant(instant: Instant, zone: ZoneId = PurlTime.UTC): MonthQuilt {
            val date = instant.atZone(zone).toLocalDate()
            return MonthQuilt(date.year, date.monthValue)
        }

        fun months(results: Map<String, DailyResult>, today: Instant = Instant.now(), zone: ZoneId = PurlTime.UTC): List<MonthQuilt> {
            val set = results.keys.mapNotNull { fromDayKey(it) }.toMutableSet()
            set.add(fromInstant(today, zone))
            return set.sortedWith(compareByDescending<MonthQuilt> { it.year }.thenByDescending { it.month })
        }
    }
}
