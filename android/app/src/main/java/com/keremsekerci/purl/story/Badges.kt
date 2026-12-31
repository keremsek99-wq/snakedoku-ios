package com.keremsekerci.purl.story

import com.keremsekerci.purl.core.PackStore
import com.keremsekerci.purl.core.ProgressData
import com.keremsekerci.purl.core.PurlTime
import java.time.Instant
import java.time.ZoneId

enum class PinHead { round, flower, star, heart }

data class PinDot(val x: Float, val y: Float, val rx: Float, val ry: Float, val filled: Boolean = true)

data class PinGlyph(
    val text: String? = null,
    val fill: String? = null,
    val stroke: String? = null,
    val dots: List<PinDot> = emptyList(),
    val lineWidth: Float = 3f,
) {
    companion object {
        fun text(s: String) = PinGlyph(text = s)
    }
}

sealed class BadgeRule {
    data class Levels(val n: Int) : BadgeRule()
    data class Chapters(val n: Int) : BadgeRule()
    data class Gold(val n: Int) : BadgeRule()
    data object GoldQuilt : BadgeRule()
    data class NoNeedle(val n: Int) : BadgeRule()
    data class Streak(val n: Int) : BadgeRule()
    data object FullMonth : BadgeRule()
    data object QuickDaily : BadgeRule()
    data object LateDaily : BadgeRule()
    data object SundayBest : BadgeRule()
    data class KittenPets(val n: Int) : BadgeRule()
    data class TunePlays(val n: Int) : BadgeRule()
    data object Event : BadgeRule()

    fun progress(s: BadgeStats): Pair<Int, Int>? = when (this) {
        is Levels -> minOf(s.levelsDone, n) to n
        is Chapters -> minOf(s.chaptersDone, n) to n
        is Gold -> minOf(s.goldStitches, n) to n
        GoldQuilt -> (if (s.goldQuilt) 1 else 0) to 1
        is NoNeedle -> minOf(s.noNeedleSolves, n) to n
        is Streak -> minOf(s.bestStreak, n) to n
        FullMonth -> (if (s.fullMonth) 1 else 0) to 1
        QuickDaily -> (if (s.quickDaily) 1 else 0) to 1
        LateDaily -> minOf(s.lateDays, 1) to 1
        SundayBest -> (if (s.sundayBest) 1 else 0) to 1
        is KittenPets -> minOf(s.kittenPets, n) to n
        is TunePlays -> minOf(s.tunePlays, n) to n
        Event -> null
    }

    fun isMet(s: BadgeStats): Boolean {
        val p = progress(s) ?: return false
        return p.first >= p.second
    }
}

data class BadgeStats(
    var levelsDone: Int = 0,
    var chaptersDone: Int = 0,
    var goldStitches: Int = 0,
    var goldQuilt: Boolean = false,
    var noNeedleSolves: Int = 0,
    var bestStreak: Int = 0,
    var fullMonth: Boolean = false,
    var quickDaily: Boolean = false,
    var lateDays: Int = 0,
    var sundayBest: Boolean = false,
    var kittenPets: Int = 0,
    var tunePlays: Int = 0,
)

data class Badge(
    val id: String,
    val title: String,
    val detail: String,
    val hint: String?,
    val rule: BadgeRule,
    val points: Int,
    val head: PinHead,
    val hex: Long,
    val glyph: PinGlyph,
) {
    val isSecret: Boolean get() = hint != null
    val gameCenterId: String get() = "com.keremsekerci.snakedoku.badge.$id"
    val isLight: Boolean
        get() {
            val r = ((hex shr 16) and 0xFF).toDouble()
            val g = ((hex shr 8) and 0xFF).toDouble()
            val b = (hex and 0xFF).toDouble()
            return (0.299 * r + 0.587 * g + 0.114 * b) / 255.0 > 0.6
        }
}

object Badges {
    const val nightOwl = "night_owl"
    const val lastMinute = "last_minute"
    const val earlyBird = "early_bird"
    const val regret = "second_thoughts"
    const val lightning = "lightning"
    const val patience = "patience"
    const val lastHole = "last_hole"
    const val showOff = "show_off"

    const val undoHoles = 30
    const val lightningSeconds = 15
    const val lightningSide = 7
    const val patienceSeconds = 600
    val nightHours = 2 until 5
    const val dailyEdgeSeconds = 5 * 60
    const val kittenPetsNeeded = 10
    const val tunePlaysNeeded = 20

    private const val goldHex = 0xD9A441L

    val all: List<Badge> = listOf(
        Badge("first_knot", "First knot", "Finish your first level.", null, BadgeRule.Levels(1), 5, PinHead.round, 0xC8553D, PinGlyph.text("1")),
        Badge("first_quilt", "First quilt", "Finish chapter 1.", null, BadgeRule.Chapters(1), 10, PinHead.flower, 0xC79A6B, PinGlyph.text("1")),
        Badge("three_quilts", "Three quilts", "Finish 3 chapters.", null, BadgeRule.Chapters(3), 20, PinHead.flower, 0xE06A55, PinGlyph.text("3")),
        Badge("ten_quilts", "Ten quilts", "Finish 10 chapters.", null, BadgeRule.Chapters(10), 50, PinHead.flower, 0x4F7F6B, PinGlyph.text("10")),
        Badge("levels_100", "100 patches", "Stitch 100 levels.", null, BadgeRule.Levels(100), 20, PinHead.round, 0x5B7DB1, PinGlyph.text("100")),
        Badge("levels_500", "500 patches", "Stitch 500 levels.", null, BadgeRule.Levels(500), 50, PinHead.round, 0x3D405B, PinGlyph.text("500")),
        Badge("levels_1000", "A thousand patches", "Stitch all 1,000 levels.", null, BadgeRule.Levels(1000), 100, PinHead.star, 0x2E3A66, PinGlyph.text("1000")),
        Badge("first_gold", "First gold stitch", "Finish a level with all 3 spools.", null, BadgeRule.Gold(1), 5, PinHead.round, goldHex,
            PinGlyph(fill = "M20 5l4.4 9 9.9 1.4-7.2 7 1.7 9.8L20 27.6l-8.8 4.6 1.7-9.8-7.2-7 9.9-1.4z")),
        Badge("gold_quilt", "Golden quilt", "Gold stitches on all 24 patches of a chapter.", null, BadgeRule.GoldQuilt, 50, PinHead.flower, goldHex, PinGlyph.text("24")),
        Badge("steady_hand", "Steady hand", "100 levels without a needle.", null, BadgeRule.NoNeedle(100), 30, PinHead.round, 0x9AA3AD,
            PinGlyph(stroke = "M9 31L27 13", dots = listOf(PinDot(29.5f, 10.5f, 3.2f, 3.2f, false)), lineWidth = 3.2f)),
        Badge("streak_7", "One week", "A 7-day daily streak.", null, BadgeRule.Streak(7), 20, PinHead.star, 0xC0392B, PinGlyph.text("7")),
        Badge("streak_30", "One month", "A 30-day daily streak.", null, BadgeRule.Streak(30), 60, PinHead.star, 0x8E2A1F, PinGlyph.text("30")),
        Badge("month_quilt", "Month quilt", "Stitch every daily patch of a month.", null, BadgeRule.FullMonth, 50, PinHead.flower, 0xB59ACB, PinGlyph.text("31")),
        Badge("quick_fingers", "Quick fingers", "Finish a daily patch in under a minute without a needle.", null, BadgeRule.QuickDaily, 25, PinHead.round, 0x7FA57A,
            PinGlyph(stroke = "M20 22v-7M16 5h8M20 5v5", dots = listOf(PinDot(20f, 22f, 12f, 12f, false)), lineWidth = 3f)),
        Badge("late_stitch", "Better late than never", "Stitch a missed day from the album.", "Some days wait in the album.",
            BadgeRule.LateDaily, 10, PinHead.round, 0xC46A7E, PinGlyph(stroke = "M8 11h24v21H8zM8 17h24M14 7v7M26 7v7", lineWidth = 2.8f)),
        Badge(nightOwl, "Night owl", "Finish a level between 2 and 5 at night.", "Stitch while the city sleeps.",
            BadgeRule.Event, 15, PinHead.round, 0x2E3A66, PinGlyph(fill = "M26 5C16 6 8 13 8 21s7 15 18 15c-7-3-11-9-11-15s4-12 11-16z")),
        Badge(lastMinute, "Just in time", "Finish the daily patch in its last 5 minutes.", "Beat the clock to tomorrow.",
            BadgeRule.Event, 20, PinHead.round, 0xA8402F,
            PinGlyph(stroke = "M11 6h18M11 34h18M13 6c0 9 14 9 14 14s-14 5-14 14M27 6c0 9-14 9-14 14s14 5 14 14", lineWidth = 2.8f)),
        Badge(earlyBird, "Early bird", "Finish a new daily patch in its first 5 minutes.", "Be first at the new patch.",
            BadgeRule.Event, 20, PinHead.round, 0xE8C76A,
            PinGlyph(stroke = "M20 4v5M20 31v5M4 20h5M31 20h5M8.7 8.7l3.5 3.5M27.8 27.8l3.5 3.5M8.7 31.3l3.5-3.5M27.8 12.2l3.5-3.5",
                dots = listOf(PinDot(20f, 20f, 7f, 7f)), lineWidth = 2.8f)),
        Badge("cat_nap", "Let sleeping cats lie", "Wake Düğüm 10 times.", "Düğüm is napping. Or is he?",
            BadgeRule.KittenPets(kittenPetsNeeded), 10, PinHead.heart, 0xE0A15E, PinGlyph.text("z z")),
        Badge("by_ear", "By ear", "Replay patch tunes 20 times.", "Some tunes are worth hearing again.",
            BadgeRule.TunePlays(tunePlaysNeeded), 10, PinHead.round, 0x5B7DB1,
            PinGlyph(stroke = "M17.5 28V8l11 4", dots = listOf(PinDot(13f, 29f, 5.5f, 4.5f)), lineWidth = 3f)),
        Badge(regret, "Second thoughts", "Take back 30 holes with Undo in one level.", "Take it back. And back. And back.",
            BadgeRule.Event, 10, PinHead.round, 0x8C6239, PinGlyph(stroke = "M14 9l-7 7 7 7M7 16h16c5 0 8 4 8 8s-3 8-8 8h-6", lineWidth = 3.2f)),
        Badge(lightning, "Lightning", "Finish a 7×7 or bigger board in 15 seconds, no needle.", "A big board, a quick hand, no needle.",
            BadgeRule.Event, 40, PinHead.star, 0xD9A441, PinGlyph(fill = "M23 3L9 23h9l-3 14 16-21h-9l3-13z")),
        Badge(patience, "Patient as a stone", "Spend 10 minutes on a level and finish it without a needle.", "Slow stitches count too.",
            BadgeRule.Event, 25, PinHead.round, 0x8A8F96, PinGlyph(fill = "M7 27c0-9 6-16 14-16s12 6 12 13-5 9-13 9-13-1-13-6z")),
        Badge(lastHole, "One hole short", "Get tangled at the last hole, then finish the level.", "So close it hurts. Finish anyway.",
            BadgeRule.Event, 20, PinHead.round, 0x6E7194,
            PinGlyph(dots = listOf(PinDot(20f, 20f, 12f, 12f, false), PinDot(20f, 20f, 3.5f, 3.5f)), lineWidth = 3f)),
        Badge(showOff, "Show-off", "Share a patch.", "Let someone else see your work.",
            BadgeRule.Event, 10, PinHead.round, 0x4F6FA8, PinGlyph(stroke = "M20 6v18M13 13l7-7 7 7M10 20v12h20V20", lineWidth = 3f)),
        Badge("sunday_best", "Sunday best", "Wear an earned needle, button set and Düğüm piece at once.", "Dress everyone up at once.",
            BadgeRule.SundayBest, 15, PinHead.heart, 0xC0392B,
            PinGlyph(fill = "M20 20L6 11v18zM20 20l14-9v18z", dots = listOf(PinDot(20f, 20f, 4f, 4f)))),
    )

    val secrets: List<Badge> get() = all.filter { it.isSecret }
    val secretCount: Int get() = secrets.size

    fun find(id: String): Badge? = all.firstOrNull { it.id == id }

    fun earned(stats: BadgeStats): Set<String> = all.filter { it.rule.isMet(stats) }.map { it.id }.toSet()

    fun secretsFound(owned: Set<String>): Int = secrets.count { owned.contains(it.id) }

    fun stats(data: ProgressData, zone: ZoneId = PurlTime.UTC): BadgeStats {
        val sewing = SewingBox.stats(data, zone)
        val perChapter = HashMap<Int, Int>()
        for (level in data.flawless) {
            val n = Chapter.fromLevel(level).number
            perChapter[n] = (perChapter[n] ?: 0) + 1
        }
        val quick = data.daily.values.any { !it.isLate && it.hints == 0 && it.seconds < 60 }
        return BadgeStats(
            levelsDone = sewing.levelsDone,
            chaptersDone = sewing.chaptersDone,
            goldStitches = data.flawless.size,
            goldQuilt = perChapter.values.any { it >= Chapter.SIZE },
            noNeedleSolves = sewing.noNeedleSolves,
            bestStreak = sewing.bestStreak,
            fullMonth = sewing.fullMonth,
            quickDaily = quick,
            lateDays = data.daily.values.count { it.isLate },
            sundayBest = sundayBest(data),
            kittenPets = data.kittenPets,
            tunePlays = data.tunePlays,
        )
    }

    fun sundayBest(data: ProgressData): Boolean {
        fun earnedPiece(slot: SewingSlot): Boolean {
            val id = data.equipped[slot.name] ?: return false
            val item = SewingBox.find(id) ?: return false
            return item.slot == slot && item.rule != SewingRule.Start && data.sewing.contains(id)
        }
        return earnedPiece(SewingSlot.needle) && earnedPiece(SewingSlot.buttons) && earnedPiece(SewingSlot.kitten)
    }

    fun percent(badge: Badge, owned: Boolean, stats: BadgeStats): Double {
        if (owned) return 100.0
        if (badge.isSecret) return 0.0
        val progress = badge.rule.progress(stats) ?: return 0.0
        if (progress.second <= 1) return 0.0
        return minOf(99.0, progress.first.toDouble() / progress.second.toDouble() * 100.0)
    }

    fun moments(
        rows: Int,
        cols: Int,
        seconds: Int,
        needles: Int,
        firstTime: Boolean,
        tangledAtLastHole: Boolean,
        dailyKey: String?,
        now: Instant = Instant.now(),
        localZone: ZoneId = ZoneId.systemDefault(),
        packs: PackStore? = null,
    ): List<String> {
        val ids = ArrayList<String>()
        val hour = now.atZone(localZone).hour
        if (hour in nightHours) ids.add(nightOwl)
        if (firstTime && rows >= lightningSide && cols >= lightningSide && needles == 0 && seconds <= lightningSeconds) {
            ids.add(lightning)
        }
        if (needles == 0 && seconds >= patienceSeconds) ids.add(patience)
        if (tangledAtLastHole) ids.add(lastHole)
        if (dailyKey != null && dailyKey == PurlTime.dayKey(now)) {
            val start = PurlTime.startOfDay(now)
            val since = now.epochSecond - start.epochSecond
            if (since < dailyEdgeSeconds) ids.add(earlyBird)
            if (86_400 - since <= dailyEdgeSeconds) ids.add(lastMinute)
        }
        return ids
    }
}
