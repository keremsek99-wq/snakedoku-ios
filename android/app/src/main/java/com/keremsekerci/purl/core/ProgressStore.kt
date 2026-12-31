package com.keremsekerci.purl.core

import com.keremsekerci.purl.services.Track
import com.keremsekerci.purl.story.Badge
import com.keremsekerci.purl.story.Badges
import com.keremsekerci.purl.story.Chapter
import com.keremsekerci.purl.story.SewingBox
import com.keremsekerci.purl.story.SewingItem
import com.keremsekerci.purl.story.SewingSlot
import com.keremsekerci.purl.story.Yarn
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

@Serializable
data class DailyResult(
    var seconds: Int = 0,
    var hints: Int = 0,
    var late: Boolean? = null,
) {
    val isLate: Boolean get() = late == true
}

@Serializable
data class SavedRun(var level: Int = 1, var path: List<Int> = emptyList(), var spools: Int = 3)

@Serializable
data class ProgressData(
    var level: Int = 1,
    var levelsSolved: Int = 0,
    var hintsUsed: Int = 0,
    var daily: Map<String, DailyResult> = emptyMap(),
    var needles: Int = startingNeedles,
    var seenPrologue: Boolean = false,
    var run: SavedRun? = null,
    var yarn: String = Yarn.terracotta.id,
    var sewing: Set<String> = emptySet(),
    var sewingSeen: Set<String> = emptySet(),
    var equipped: Map<String, String> = emptyMap(),
    var sewingBonus: Set<String> = emptySet(),
    var noNeedleSolves: Int = 0,
    var tangles: Int = 0,
    var flawless: Set<Int> = emptySet(),
    var freeBoxDay: String = "",
    var freeBoxes: Int = 0,
    var seenTangleTip: Boolean = false,
    var deliveredPurchases: Set<String> = emptySet(),
    var badges: Set<String> = emptySet(),
    var badgesSeen: Set<String> = emptySet(),
    var kittenPets: Int = 0,
    var tunePlays: Int = 0,
    var weekKey: String = "",
    var weekLevels: Int = 0,
) {
    companion object {
        const val startingNeedles = 3
        const val needlesPerChapter = 3
        const val needlesPerBox = 2
        const val freeBoxesPerDay = 3
    }
}

/** What one check of the sewing box turned up. Lives next to the store, not in the save file. */
data class SewingUpdate(var items: List<SewingItem> = emptyList(), var bonusNeedles: Int = 0) {
    val isEmpty: Boolean get() = items.isEmpty() && bonusNeedles == 0
}

/**
 * Progress lives in one JSON file. No accounts, no server.
 * Every field is optional on read so saves from older builds still load.
 */
class ProgressStore(private val file: File? = null, seed: ProgressData? = null) {
    var data: ProgressData = when {
        seed != null -> seed
        file != null && file.exists() -> decode(file) ?: ProgressData()
        else -> ProgressData()
    }
        private set

    var newSewing = SewingUpdate()
    var waitingInBox = SewingUpdate()
    var newBadges: List<Badge> = emptyList()

    private val listeners = mutableListOf<() -> Unit>()

    init {
        waitingInBox = refreshSewing(announce = false)
    }

    fun observe(listener: () -> Unit): () -> Unit {
        listeners += listener
        return { listeners -= listener }
    }

    private fun touch() {
        listeners.toList().forEach { it() }
    }

    fun recordLevel(number: Int, hints: Int, flawless: Boolean = false, now: Instant = Instant.now()): Boolean {
        val firstTime = number >= data.level
        if (firstTime) {
            data.level = number + 1
            countWeekLevel(now)
        }
        data.levelsSolved += 1
        data.hintsUsed += hints
        if (firstTime && hints == 0) data.noNeedleSolves += 1
        if (flawless) data.flawless = data.flawless + number
        if (data.run?.level == number) data.run = null
        val completed = firstTime && Chapter.isLastPatch(number)
        if (completed) data.needles += ProgressData.needlesPerChapter
        save()
        refreshSewing()
        return completed
    }

    fun recordDaily(key: String, seconds: Int, hints: Int, late: Boolean = false) {
        if (data.daily[key] == null) {
            data.daily = data.daily + (key to DailyResult(seconds, hints, if (late) true else null))
        }
        data.hintsUsed += hints
        save()
        refreshSewing()
    }

    fun recordTangle() {
        data.tangles += 1
        save()
        refreshSewing()
    }

    fun refreshSewing(announce: Boolean = true): SewingUpdate {
        refreshBadges(announce)
        val earned = SewingBox.earned(SewingBox.stats(data))
        val fresh = earned - data.sewing
        val update = SewingUpdate()
        if (fresh.isNotEmpty()) {
            data.sewing = data.sewing + fresh
            val starters = SewingBox.all.filter { it.rule is com.keremsekerci.purl.story.SewingRule.Start }.map { it.id }.toSet()
            data.sewingSeen = data.sewingSeen + fresh.intersect(starters)
            update.items = SewingBox.everything.filter { fresh.contains(it.id) && it.id !in starters }
        }
        for (slot in SewingBox.completeSlots(data.sewing)) {
            if (slot.name in data.sewingBonus) continue
            data.sewingBonus = data.sewingBonus + slot.name
            data.needles += SewingBox.needlesPerSet
            update.bonusNeedles += SewingBox.needlesPerSet
        }
        if (fresh.isEmpty() && update.bonusNeedles == 0) return update
        save()
        if (announce && !update.isEmpty) {
            newSewing = SewingUpdate(newSewing.items + update.items, newSewing.bonusNeedles + update.bonusNeedles)
        }
        return update
    }

    val sewingComplete: Boolean get() = SewingBox.all.all { owns(it) }

    fun owns(item: SewingItem): Boolean = item.rule is com.keremsekerci.purl.story.SewingRule.Start || data.sewing.contains(item.id)

    fun equipped(slot: SewingSlot): SewingItem? {
        val id = data.equipped[slot.name]
        if (id != null) {
            val item = SewingBox.find(id)
            if (item != null && item.slot == slot && owns(item)) return item
        }
        return SewingBox.defaultItem(slot)
    }

    fun equip(item: SewingItem?, slot: SewingSlot) {
        if (!slot.wearable) return
        if (item != null) {
            if (item.slot != slot || !owns(item) || data.equipped[slot.name] == item.id) return
            data.equipped = data.equipped + (slot.name to item.id)
        } else {
            if (data.equipped[slot.name] == null) return
            data.equipped = data.equipped - slot.name
        }
        save()
        refreshSewing()
    }

    val unseenSewing: List<SewingItem>
        get() = SewingBox.everything.filter { data.sewing.contains(it.id) && !data.sewingSeen.contains(it.id) }

    fun refreshBadges(announce: Boolean = true): List<Badge> {
        val fresh = Badges.earned(Badges.stats(data)) - data.badges
        if (fresh.isEmpty()) return emptyList()
        val found = Badges.all.filter { fresh.contains(it.id) }
        data.badges = data.badges + fresh
        save()
        badgesChanged(found, announce)
        return found
    }

    fun award(id: String): Boolean {
        val badge = Badges.find(id) ?: return false
        if (badge.rule !is com.keremsekerci.purl.story.BadgeRule.Event || data.badges.contains(id)) return false
        data.badges = data.badges + id
        save()
        badgesChanged(listOf(badge), announce = true)
        refreshSewing()
        return true
    }

    fun hasBadge(id: String): Boolean = data.badges.contains(id)

    val unseenBadges: List<Badge>
        get() = Badges.all.filter { data.badges.contains(it.id) && !data.badgesSeen.contains(it.id) }

    fun markBadgesSeen() {
        if (data.badges.all { it in data.badgesSeen }) return
        data.badgesSeen = data.badgesSeen + data.badges
        save()
    }

    fun petKitten() {
        data.kittenPets += 1
        save()
        if (data.kittenPets <= Badges.kittenPetsNeeded) refreshSewing()
    }

    fun countTunePlay() {
        data.tunePlays += 1
        save()
        if (data.tunePlays <= Badges.tunePlaysNeeded) refreshSewing()
    }

    private fun badgesChanged(found: List<Badge>, announce: Boolean) {
        if (announce) newBadges = newBadges + found
        if (announce) found.forEach { Track.badgeEarned(it.id) } else Track.badgesBackfilled(found.size)
        touch()
    }

    fun weekLevels(now: Instant = Instant.now()): Int =
        if (data.weekKey == PurlTime.weekKey(now)) data.weekLevels else 0

    private fun countWeekLevel(now: Instant) {
        val key = PurlTime.weekKey(now)
        if (data.weekKey != key) {
            data.weekKey = key
            data.weekLevels = 0
        }
        data.weekLevels += 1
    }

    fun markSewingSeen() {
        if (!waitingInBox.isEmpty) waitingInBox = SewingUpdate()
        if (data.sewing.all { it in data.sewingSeen }) return
        data.sewingSeen = data.sewingSeen + data.sewing
        save()
    }

    fun result(key: String): DailyResult? = data.daily[key]

    fun useNeedle(): Boolean {
        if (data.needles <= 0) return false
        data.needles -= 1
        save()
        return true
    }

    fun addNeedles(count: Int) {
        data.needles += maxOf(0, count)
        save()
    }

    fun freeBoxesLeft(today: String = PurlTime.dayKey(Instant.now())): Int {
        if (data.freeBoxDay != today) return ProgressData.freeBoxesPerDay
        return maxOf(0, ProgressData.freeBoxesPerDay - data.freeBoxes)
    }

    fun openFreeBox(today: String = PurlTime.dayKey(Instant.now())): Boolean {
        if (freeBoxesLeft(today) <= 0) return false
        if (data.freeBoxDay != today) {
            data.freeBoxDay = today
            data.freeBoxes = 0
        }
        data.freeBoxes += 1
        data.needles += ProgressData.needlesPerBox
        save()
        return true
    }

    fun isFlawless(level: Int): Boolean = level in data.flawless

    fun addPurchasedNeedles(count: Int, transaction: String): Boolean {
        if (transaction in data.deliveredPurchases) return false
        data.deliveredPurchases = data.deliveredPurchases + transaction
        data.needles += maxOf(0, count)
        save()
        return true
    }

    fun markTangleTipSeen() {
        if (data.seenTangleTip) return
        data.seenTangleTip = true
        save()
    }

    val yarn: Yarn
        get() {
            val chosen = Yarn.find(data.yarn)
            return if (chosen.isOwned(data.level)) chosen else Yarn.terracotta
        }

    fun chooseYarn(yarn: Yarn) {
        if (!yarn.isOwned(data.level) || data.yarn == yarn.id) return
        data.yarn = yarn.id
        save()
    }

    fun markPrologueSeen() {
        if (data.seenPrologue) return
        data.seenPrologue = true
        save()
    }

    fun saveRun(level: Int, path: List<Int>, spools: Int) {
        val run = SavedRun(level, path, spools)
        if (data.run == run) return
        data.run = if (path.size > 1 || spools < 3) run else null
        save()
    }

    fun savedRun(level: Int): SavedRun? {
        val run = data.run ?: return null
        return if (run.level == level) run else null
    }

    fun streak(today: Instant = Instant.now(), zone: ZoneId = PurlTime.UTC): Int {
        fun onTime(day: LocalDate): Boolean {
            val key = day.format(DateTimeFormatter.ISO_LOCAL_DATE)
            val result = data.daily[key] ?: return false
            return !result.isLate
        }
        var day = today.atZone(zone).toLocalDate()
        if (!onTime(day)) day = day.minusDays(1)
        var count = 0
        while (onTime(day)) {
            count += 1
            day = day.minusDays(1)
        }
        return count
    }

    fun clearNewSewing() {
        newSewing = SewingUpdate()
        touch()
    }

    fun consumeBadgeToast(): Badge? {
        if (newBadges.isEmpty()) return null
        val first = newBadges.first()
        newBadges = newBadges.drop(1)
        touch()
        return first
    }

    private fun save() {
        val target = file ?: run { touch(); return }
        try {
            target.parentFile?.mkdirs()
            val raw = json.encodeToString(data)
            val tmp = File(target.parentFile, target.name + ".tmp")
            tmp.writeText(raw)
            if (!tmp.renameTo(target)) tmp.copyTo(target, overwrite = true)
        } catch (_: Exception) {
        }
        touch()
    }

    companion object {
        val json: Json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
            explicitNulls = false
            isLenient = true
        }

        fun decode(file: File): ProgressData? = try {
            json.decodeFromString(ProgressData.serializer(), file.readText())
        } catch (_: Exception) {
            null
        }

        fun decode(raw: String): ProgressData = json.decodeFromString(ProgressData.serializer(), raw)
    }
}
