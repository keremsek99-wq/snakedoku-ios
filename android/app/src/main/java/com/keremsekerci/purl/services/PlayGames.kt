package com.keremsekerci.purl.services

/**
 * Google Play Games is not wired. The leaderboard ids match the iOS Game Center
 * boards so they can be created later with the same meaning. Calls are no-ops.
 *
 * - daily_time: today's patch, lowest time wins, resets 00:00 UTC. +30s per needle.
 * - level: furthest level reached.
 * - gold: gold-stitched levels.
 * - weekly_levels: first-time solves this week, resets Mondays 00:00 UTC.
 * - speed_week: fastest 7×7 or bigger board without a needle, resets Mondays.
 * Achievements would use [com.keremsekerci.purl.story.Badge.gameCenterId].
 */
object PlayGames {
    const val DAILY_BOARD = "com.keremsekerci.snakedoku.daily_time"
    const val LEVEL_BOARD = "com.keremsekerci.snakedoku.level"
    const val GOLD_BOARD = "com.keremsekerci.snakedoku.gold"
    const val WEEKLY_BOARD = "com.keremsekerci.snakedoku.weekly_levels"
    const val SPEED_BOARD = "com.keremsekerci.snakedoku.speed_week"
    const val SPEED_SIDE = 7
    const val NEEDLE_PENALTY = 30
    const val connected = false

    fun leaderboardScore(seconds: Int, needles: Int): Int = maxOf(1, seconds) + maxOf(0, needles) * NEEDLE_PENALTY

    fun submitDaily(seconds: Int, needles: Int) = Unit
    fun levelFinished(rows: Int, cols: Int, seconds: Int, needles: Int, firstTime: Boolean) = Unit
    fun syncBadges() = Unit
}
