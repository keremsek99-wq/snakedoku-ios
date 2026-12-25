package com.keremsekerci.purl.core

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.time.temporal.TemporalAdjusters
import java.util.Locale

/** The daily patch changes at 00:00 UTC, the same moment a daily leaderboard would reset. */
object PurlTime {
    val UTC: ZoneId = ZoneOffset.UTC
    private val dayFmt = DateTimeFormatter.ISO_LOCAL_DATE

    fun dayKey(instant: Instant, zone: ZoneId = UTC): String =
        instant.atZone(zone).toLocalDate().format(dayFmt)

    fun dateFromKey(key: String, zone: ZoneId = UTC): Instant? {
        val parts = key.split("-")
        if (parts.size != 3) return null
        val y = parts[0].toIntOrNull() ?: return null
        val m = parts[1].toIntOrNull() ?: return null
        val d = parts[2].toIntOrNull() ?: return null
        return try {
            LocalDate.of(y, m, d).atTime(12, 0).atZone(zone).toInstant()
        } catch (_: Exception) {
            null
        }
    }

    fun startOfDay(instant: Instant, zone: ZoneId = UTC): Instant =
        instant.atZone(zone).toLocalDate().atStartOfDay(zone).toInstant()

    fun plusDays(instant: Instant, days: Long, zone: ZoneId = UTC): Instant =
        instant.atZone(zone).plusDays(days).toInstant()

    /** Monday 00:00 UTC that starts the week holding [instant]. */
    fun weekKey(instant: Instant): String {
        val date = instant.atZone(UTC).toLocalDate()
        val monday = date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
        return monday.format(dayFmt)
    }

    fun localDate(instant: Instant, zone: ZoneId): LocalDate = instant.atZone(zone).toLocalDate()

    fun displayDay(key: String, wide: Boolean = true, locale: Locale = Locale.getDefault()): String {
        val date = dateFromKey(key) ?: return key
        val local = date.atZone(UTC).toLocalDate()
        val pattern = if (wide) "MMMM d" else "MMM d"
        return local.format(DateTimeFormatter.ofPattern(pattern, locale))
    }

    fun monthTitle(year: Int, month: Int, locale: Locale = Locale.getDefault()): String {
        val date = LocalDate.of(year, month, 1)
        return date.format(DateTimeFormatter.ofPattern("MMMM yyyy", locale))
    }

    fun shortTime(instant: Instant, zone: ZoneId, locale: Locale = Locale.getDefault()): String {
        val time = instant.atZone(zone).toLocalTime()
        return time.format(DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT).withLocale(locale))
    }

    /** Weekday initials, Monday first. */
    fun weekdayLetters(locale: Locale = Locale.getDefault()): List<String> {
        return DayOfWeek.entries.map { day ->
            day.getDisplayName(java.time.format.TextStyle.NARROW, locale)
        }
    }
}

fun String.kicker(locale: Locale = Locale.getDefault()): String = uppercase(locale)
