package com.keremsekerci.purl.story

import com.keremsekerci.purl.core.ProgressData
import com.keremsekerci.purl.core.PurlTime
import java.time.LocalDate
import java.time.ZoneId

enum class SewingSlot { needle, buttons, thimble, kitten;
    val wearable: Boolean get() = this != thimble
}

data class SewingStats(
    var chaptersDone: Int = 0,
    var levelsDone: Int = 0,
    var noNeedleSolves: Int = 0,
    var tangles: Int = 0,
    var dailyCount: Int = 0,
    var bestStreak: Int = 0,
    var bestMonth: Int = 0,
    var fullMonth: Boolean = false,
    var secretPins: Int = 0,
)

sealed class SewingRule {
    data object Start : SewingRule()
    data class ChapterDone(val n: Int) : SewingRule()
    data class Levels(val n: Int) : SewingRule()
    data class NoNeedle(val n: Int) : SewingRule()
    data class Streak(val n: Int) : SewingRule()
    data class Dailies(val n: Int) : SewingRule()
    data class DailiesInMonth(val n: Int) : SewingRule()
    data object FullMonth : SewingRule()
    data object FirstTangle : SewingRule()
    data class SecretPins(val n: Int) : SewingRule()

    fun isMet(s: SewingStats): Boolean {
        val progress = progress(s) ?: return true
        return progress.first >= progress.second
    }

    fun progress(s: SewingStats): Pair<Int, Int>? = when (this) {
        Start -> null
        is ChapterDone -> minOf(s.chaptersDone, n) to n
        is Levels -> minOf(s.levelsDone, n) to n
        is NoNeedle -> minOf(s.noNeedleSolves, n) to n
        is Streak -> minOf(s.bestStreak, n) to n
        is Dailies -> minOf(s.dailyCount, n) to n
        is DailiesInMonth -> minOf(s.bestMonth, n) to n
        FullMonth -> (if (s.fullMonth) 1 else 0) to 1
        FirstTangle -> minOf(s.tangles, 1) to 1
        is SecretPins -> minOf(s.secretPins, n) to n
    }
}

data class SewingItem(
    val id: String,
    val slot: SewingSlot,
    val name: String,
    val rule: SewingRule,
    val mainHex: Long,
    val accentHex: Long,
) {
    val isLight: Boolean
        get() {
            val r = ((mainHex shr 16) and 0xFF).toDouble()
            val g = ((mainHex shr 8) and 0xFF).toDouble()
            val b = (mainHex and 0xFF).toDouble()
            return (0.299 * r + 0.587 * g + 0.114 * b) / 255.0 > 0.55
        }
}

object SewingBox {
    const val needlesPerSet = 5

    val all: List<SewingItem> = listOf(
        SewingItem("needle.steel", SewingSlot.needle, "Steel needle", SewingRule.Start, 0x9AA3AD, 0x6B737C),
        SewingItem("needle.brass", SewingSlot.needle, "Brass needle", SewingRule.NoNeedle(10), 0xC9A227, 0x8E6F12),
        SewingItem("needle.redbead", SewingSlot.needle, "Red bead needle", SewingRule.Streak(7), 0xB0B7BE, 0xC0392B),
        SewingItem("needle.net", SewingSlot.needle, "Grandpa's net needle", SewingRule.ChapterDone(3), 0xB98B5E, 0x7A5634),
        SewingItem("needle.snowflake", SewingSlot.needle, "Snowflake needle", SewingRule.ChapterDone(4), 0xE6EEF5, 0x8FA9C9),
        SewingItem("needle.silver", SewingSlot.needle, "Silver needle", SewingRule.NoNeedle(50), 0xD9DEE3, 0x9BA4AD),
        SewingItem("needle.moon", SewingSlot.needle, "Moon needle", SewingRule.Streak(30), 0x2E3A66, 0xF2D27A),
        SewingItem("buttons.mustard", SewingSlot.buttons, "Mustard", SewingRule.Start, 0xD9A441, 0xA87A22),
        SewingItem("buttons.wood", SewingSlot.buttons, "Wood", SewingRule.ChapterDone(1), 0xC79A6B, 0x8C6239),
        SewingItem("buttons.shell", SewingSlot.buttons, "Seashell", SewingRule.ChapterDone(2), 0xF0DCC8, 0xC29A7A),
        SewingItem("buttons.buoy", SewingSlot.buttons, "Buoy", SewingRule.ChapterDone(3), 0xE06A55, 0xA8402F),
        SewingItem("buttons.snow", SewingSlot.buttons, "Snow", SewingRule.ChapterDone(4), 0xE9F0F7, 0x8FA9C9),
        SewingItem("buttons.cookie", SewingSlot.buttons, "Cookie", SewingRule.ChapterDone(5), 0xD4A06A, 0x9A6A3C),
        SewingItem("buttons.pearl", SewingSlot.buttons, "Pearl", SewingRule.ChapterDone(6), 0xF6F1EA, 0xCFC4B5),
        SewingItem("buttons.kraft", SewingSlot.buttons, "Kraft card", SewingRule.ChapterDone(7), 0xC9A97F, 0x8E7151),
        SewingItem("buttons.stamp", SewingSlot.buttons, "Postage stamp", SewingRule.ChapterDone(8), 0xA8CBB8, 0x4F7F6B),
        SewingItem("buttons.pastel", SewingSlot.buttons, "Pastel", SewingRule.ChapterDone(9), 0xF2C9CF, 0xB59ACB),
        SewingItem("buttons.gold", SewingSlot.buttons, "Gold rim", SewingRule.ChapterDone(10), 0xF3E6C4, 0xC9A227),
        SewingItem("thimble.cotton", SewingSlot.thimble, "Cotton thimble", SewingRule.Dailies(1), 0xF4EFE6, 0xC8BBA6),
        SewingItem("thimble.copper", SewingSlot.thimble, "Copper thimble", SewingRule.Streak(3), 0xC07A4F, 0x8A5232),
        SewingItem("thimble.porcelain", SewingSlot.thimble, "Porcelain thimble", SewingRule.Streak(14), 0xF7F7F4, 0x4F6FA8),
        SewingItem("thimble.flower", SewingSlot.thimble, "Flowered thimble", SewingRule.DailiesInMonth(15), 0xF3DCE0, 0xC46A7E),
        SewingItem("thimble.month", SewingSlot.thimble, "Month thimble", SewingRule.FullMonth, 0xE8C76A, 0xA8862C),
        SewingItem("kitten.ribbon", SewingSlot.kitten, "Red ribbon", SewingRule.FirstTangle, 0xC0392B, 0x8E2A1F),
        SewingItem("kitten.bell", SewingSlot.kitten, "Little bell", SewingRule.Dailies(10), 0xE0B84C, 0xA8862C),
        SewingItem("kitten.scarf", SewingSlot.kitten, "Scarf", SewingRule.Levels(100), 0x5B7DB1, 0xE9F0F7),
        SewingItem("kitten.bowtie", SewingSlot.kitten, "Bow tie", SewingRule.Levels(250), 0x3D405B, 0x6E7194),
        SewingItem("kitten.crown", SewingSlot.kitten, "Knitted crown", SewingRule.Levels(500), 0xD9A441, 0xC8553D),
    )

    val detectiveCap = SewingItem(
        "kitten.cap", SewingSlot.kitten, "Detective cap",
        SewingRule.SecretPins(Badges.secretCount), 0xA67C52, 0x5E4630,
    )

    val everything: List<SewingItem> = all + detectiveCap

    fun find(id: String): SewingItem? = everything.firstOrNull { it.id == id }
    fun items(slot: SewingSlot): List<SewingItem> = all.filter { it.slot == slot }
    fun shown(slot: SewingSlot): List<SewingItem> = everything.filter { it.slot == slot }
    fun defaultItem(slot: SewingSlot): SewingItem? = items(slot).firstOrNull { it.rule == SewingRule.Start }

    fun earned(stats: SewingStats): Set<String> = everything.filter { it.rule.isMet(stats) }.map { it.id }.toSet()

    fun completeSlots(owned: Set<String>): Set<SewingSlot> =
        SewingSlot.entries.filter { slot -> items(slot).all { owned.contains(it.id) } }.toSet()

    fun stats(data: ProgressData, zone: ZoneId = PurlTime.UTC): SewingStats {
        val days = data.daily.keys.mapNotNull { PurlTime.dateFromKey(it, zone) }
            .map { it.atZone(zone).toLocalDate() }.toSet()
        val onTimeDays = data.daily.filterValues { !it.isLate }.keys
            .mapNotNull { PurlTime.dateFromKey(it, zone) }
            .map { it.atZone(zone).toLocalDate() }.toSet()
        val months = monthCounts(days)
        val levelsDone = maxOf(0, data.level - 1)
        return SewingStats(
            chaptersDone = levelsDone / Chapter.SIZE,
            levelsDone = levelsDone,
            noNeedleSolves = data.noNeedleSolves,
            tangles = data.tangles,
            dailyCount = days.size,
            bestStreak = longestRun(onTimeDays),
            bestMonth = months.values.maxOrNull() ?: 0,
            fullMonth = months.any { (month, count) -> month.lengthOfMonth() == count },
            secretPins = Badges.secretsFound(data.badges),
        )
    }

    fun longestRun(days: Set<LocalDate>): Int {
        var best = 0
        for (day in days) {
            if (days.contains(day.minusDays(1))) continue
            var length = 1
            var next = day
            while (days.contains(next.plusDays(1))) {
                length += 1
                next = next.plusDays(1)
            }
            best = maxOf(best, length)
        }
        return best
    }

    fun monthCounts(days: Set<LocalDate>): Map<java.time.YearMonth, Int> {
        val counts = HashMap<java.time.YearMonth, Int>()
        for (day in days) {
            val month = java.time.YearMonth.from(day)
            counts[month] = (counts[month] ?: 0) + 1
        }
        return counts
    }
}
