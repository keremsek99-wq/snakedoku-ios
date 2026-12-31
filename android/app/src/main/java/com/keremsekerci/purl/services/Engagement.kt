package com.keremsekerci.purl.services

import com.keremsekerci.purl.core.ProgressStore
import com.keremsekerci.purl.core.PurlTime
import com.keremsekerci.purl.story.Chapter
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime

/** Local reminders for the daily patch. Scheduling uses AlarmManager on Android; the plan is pure. */
object Reminders {
    const val onKey = "dailyReminderOn"
    const val askedKey = "dailyReminderAsked"
    const val offKey = "dailyReminderOff"
    const val hoursKey = "playHours"
    var prefs: KeyValueStore = MemoryStore()

    enum class Kind { daily, streak, cat, chapter, quilt, last }

    data class Plan(val date: Instant, val kind: Kind)

    data class Context(
        var streak: Int = 0,
        var solvedToday: Boolean = false,
        var patchesToMemory: Int = Chapter.SIZE,
        var chapterTitle: String = "",
        var patchesStitched: Int = 0,
    )

    val isOn: Boolean get() = prefs.getBoolean(onKey)
    val wasAsked: Boolean get() = prefs.getBoolean(askedKey)
    val isOff: Boolean get() = prefs.getBoolean(offKey)

    fun markAsked() { prefs.setBoolean(askedKey, true) }

    fun enable() {
        markAsked()
        prefs.setBoolean(onKey, true)
        prefs.setBoolean(offKey, false)
    }

    fun disable() {
        prefs.setBoolean(onKey, false)
        prefs.setBoolean(offKey, true)
    }

    fun recordVisit(now: Instant = Instant.now(), zone: ZoneId = ZoneId.systemDefault()) {
        val hours = prefs.getIntList(hoursKey).toMutableList()
        hours.add(now.atZone(zone).hour)
        prefs.setIntList(hoursKey, hours.takeLast(10))
    }

    fun preferredHour(hours: List<Int>): Int {
        if (hours.isEmpty()) return 19
        val sorted = hours.sorted()
        return minOf(21, maxOf(9, sorted[sorted.size / 2]))
    }

    fun context(progress: ProgressStore, now: Instant = Instant.now()): Context {
        val level = progress.data.level
        val chapter = Chapter.fromLevel(level)
        return Context(
            streak = progress.streak(now),
            solvedToday = progress.result(PurlTime.dayKey(now)) != null,
            patchesToMemory = maxOf(1, chapter.lastLevel - level + 1),
            chapterTitle = chapter.title(),
            patchesStitched = progress.data.levelsSolved,
        )
    }

    fun dailyReset(after: Instant): Instant {
        val start = PurlTime.startOfDay(after)
        return PurlTime.plusDays(start, 1)
    }

    fun plan(context: Context, now: Instant, hour: Int, zone: ZoneId = ZoneId.systemDefault()): List<Plan> {
        val out = ArrayList<Plan>()
        val start = now.atZone(zone).toLocalDate().atStartOfDay(zone)
        val soonest = now.plusSeconds(15 * 60)

        fun at(dayOffset: Int, h: Int): Instant =
            start.plusDays(dayOffset.toLong()).withHour(h).withMinute(0).withSecond(0).withNano(0).toInstant()

        if (!context.solvedToday) {
            val reset = dailyReset(now)
            if (context.streak >= 2) {
                var fire = reset.minusSeconds(3 * 3600)
                val local = fire.atZone(zone).hour
                if (local >= 22 || local < 9) fire = at(0, 20)
                if (fire.isAfter(soonest) && fire.isBefore(reset)) out.add(Plan(fire, Kind.streak))
            } else {
                val today = at(0, hour)
                if (today.isAfter(soonest) && today.isBefore(reset)) out.add(Plan(today, Kind.daily))
            }
        }
        val later = listOf(
            1 to Kind.daily,
            2 to Kind.cat,
            3 to if (context.patchesToMemory <= 5) Kind.chapter else Kind.quilt,
            5 to if (context.patchesToMemory <= 5) Kind.quilt else Kind.chapter,
            7 to Kind.last,
        )
        for ((offset, kind) in later) {
            val date = at(offset, hour)
            if (date.isAfter(soonest)) out.add(Plan(date, kind))
        }
        return out
    }

    fun copy(kind: Kind, context: Context, closes: Instant, zone: ZoneId = ZoneId.systemDefault()): Pair<String, String> {
        return when (kind) {
            Kind.daily -> "Today's patch is ready" to "Nine left a fresh patch on the table. One thread, every hole."
            Kind.streak -> {
                val time = PurlTime.shortTime(closes, zone)
                "Keep your ${context.streak}-day streak" to "Today's patch is still open until $time."
            }
            Kind.cat -> "Düğüm is sitting on the quilt" to "A new patch is waiting under the cat. One thread, every hole."
            Kind.chapter -> {
                val title = if (context.patchesToMemory <= 1) "One patch to the next memory"
                else "${context.patchesToMemory} patches to the next memory"
                title to "Nine has one more story to tell from ${context.chapterTitle}."
            }
            Kind.quilt -> "Your quilt has room for more" to if (context.patchesStitched >= 2) {
                "${context.patchesStitched} patches stitched so far. Today's puzzle takes a few minutes."
            } else {
                "Today's puzzle takes a few minutes. One thread, every hole."
            }
            Kind.last -> "Nine kept your thread" to "Today's patch is on the table whenever you're ready."
        }
    }
}

object ReviewMoments {
    const val chapterKey = "reviewAskedChapter"
    const val streakKey = "reviewAskedStreak"
    const val levelKey = "reviewAskedLevel"
    var prefs: KeyValueStore = MemoryStore()

    fun shouldAskAfterLevel(level: Int, flawless: Boolean): Boolean {
        if (level < 8 || !flawless || prefs.getBoolean(levelKey)) return false
        prefs.setBoolean(levelKey, true)
        return true
    }

    fun shouldAskAfterChapter(number: Int): Boolean {
        if (number < 1 || prefs.getBoolean(chapterKey)) return false
        prefs.setBoolean(chapterKey, true)
        return true
    }

    fun shouldAskAfterStreak(streak: Int): Boolean {
        if (streak < 3 || prefs.getBoolean(streakKey)) return false
        prefs.setBoolean(streakKey, true)
        return true
    }
}

object DeepLink {
    const val scheme = "purlyarn"

    enum class Target { sewingBox, pins, album }

    fun route(uri: String): Target? = parse(uri)

    private fun parse(uri: String): Target? {
        val schemeEnd = uri.indexOf("://")
        if (schemeEnd < 0) return null
        val schemePart = uri.substring(0, schemeEnd)
        if (!schemePart.equals(scheme, ignoreCase = true)) return null
        val rest = uri.substring(schemeEnd + 3)
        val host = rest.substringBefore('/').substringBefore('?').lowercase()
        return when (host) {
            "sewing-box" -> Target.sewingBox
            "pins" -> Target.pins
            "album" -> Target.album
            else -> null
        }
    }
}

object AppLinks {
    const val site = "https://keremsek99-wq.github.io/snakedoku-ios/"
    const val privacy = "https://keremsek99-wq.github.io/snakedoku-ios/privacy.html"
    const val terms = "https://keremsek99-wq.github.io/snakedoku-ios/terms.html"
    const val support = "https://keremsek99-wq.github.io/snakedoku-ios/support.html"
    /** Play listing. The iOS app shares the App Store url instead. */
    const val playStore = "https://play.google.com/store/apps/details?id=com.keremsekerci.purl"
}

enum class PurlMood { normal, happy, tangled, blink }

object BoardMood {
    /** Swift's timeIntervalSinceReferenceDate epoch is 2001-01-01. */
    private const val referenceEpoch = 978307200.0

    fun mood(mood: PurlMood, epochSeconds: Double, idle: Boolean): PurlMood {
        if (!idle || mood != PurlMood.normal) return mood
        val reference = epochSeconds - referenceEpoch
        var phase = reference % 4.0
        if (phase < 0) phase += 4.0
        return if (phase < 0.2) PurlMood.blink else PurlMood.normal
    }
}

data class Pt(val x: Double, val y: Double)

object TutorialHand {
    fun point(points: List<Pt>, t: Double): Pt {
        val first = points.firstOrNull() ?: return Pt(0.0, 0.0)
        if (points.size < 2) return first
        val lengths = ArrayList<Double>()
        for (i in 1 until points.size) {
            val dx = points[i].x - points[i - 1].x
            val dy = points[i].y - points[i - 1].y
            lengths.add(kotlin.math.hypot(dx, dy))
        }
        var remaining = t.coerceIn(0.0, 1.0) * lengths.sum()
        for (i in 1 until points.size) {
            val segment = lengths[i - 1]
            if (remaining <= segment || i == points.lastIndex) {
                val f = if (segment > 0) minOf(1.0, remaining / segment) else 0.0
                return Pt(
                    points[i - 1].x + (points[i].x - points[i - 1].x) * f,
                    points[i - 1].y + (points[i].y - points[i - 1].y) * f,
                )
            }
            remaining -= segment
        }
        return points.last()
    }
}
