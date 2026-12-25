package com.keremsekerci.purl.core

import java.time.Instant
import java.time.ZoneId
import kotlinx.serialization.json.Json

/**
 * Bundled puzzles: the level ladder and one daily puzzle per calendar day.
 * The JSON is the same pack the iOS app ships (`levels.json`, `daily.json`).
 */
class PackStore(val levels: List<Puzzle>, val dailies: Map<String, Puzzle>, val dailyKeys: List<String>) {
    /** 1-based. Past the end of the bundled ladder the ladder repeats from level 201. */
    fun level(number: Int): Puzzle? {
        if (levels.isEmpty()) return null
        val n = maxOf(1, number)
        if (n <= levels.size) return levels[n - 1]
        val loopStart = minOf(200, levels.size - 1)
        val span = levels.size - loopStart
        return levels[loopStart + (n - 1 - loopStart) % span]
    }

    fun daily(instant: Instant, zone: ZoneId = PurlTime.UTC): Puzzle? {
        val key = PurlTime.dayKey(instant, zone)
        dailies[key]?.let { return it }
        if (dailyKeys.isEmpty()) return null
        val parts = instant.atZone(zone)
        val seed = parts.year * 372 + parts.monthValue * 31 + parts.dayOfMonth
        return dailies[dailyKeys[Math.floorMod(seed, dailyKeys.size)]]
    }

    fun daily(key: String, zone: ZoneId = PurlTime.UTC): Puzzle? {
        dailies[key]?.let { return it }
        val date = PurlTime.dateFromKey(key, zone) ?: return null
        return daily(date, zone)
    }

    companion object {
        val json: Json = Json { ignoreUnknownKeys = true; isLenient = true }

        fun decode(levelsJson: String, dailyJson: String): PackStore {
            val levels = json.decodeFromString(LevelPackFile.serializer(), levelsJson)
                .levels.mapNotNull { it.puzzle() }
            val days = json.decodeFromString(DailyPackFile.serializer(), dailyJson).days
            val map = LinkedHashMap<String, Puzzle>()
            val keys = ArrayList<String>()
            for (record in days) {
                val date = record.date ?: continue
                val puzzle = record.puzzle() ?: continue
                map[date] = puzzle
                keys.add(date)
            }
            return PackStore(levels, map, keys)
        }
    }
}
