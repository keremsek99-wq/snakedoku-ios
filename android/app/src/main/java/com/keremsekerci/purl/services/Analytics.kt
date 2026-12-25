package com.keremsekerci.purl.services

import com.keremsekerci.purl.story.Badges

/**
 * Anonymous gameplay signals, matching the iOS TelemetryDeck event names.
 * TelemetryDeck's iOS SDK is not bundled here: events are recorded only when an
 * app id is configured and this process is not a unit test, and even then they
 * stay on device (log) until an Android TelemetryDeck SDK is added.
 * Nothing typed by the player is included.
 */
object Analytics {
    var isOn: Boolean = false
        private set
    var appId: String? = null
    private val log = ArrayList<Pair<String, Map<String, String>>>()

    val runningTests: Boolean get() = System.getProperty("purl.tests") == "true"

    fun start() {
        if (isOn || runningTests) return
        val id = appId?.trim().orEmpty()
        if (id.isEmpty()) return
        isOn = true
    }

    fun signal(name: String, parameters: Map<String, String> = emptyMap()) {
        if (!isOn) return
        log.add(name to parameters)
    }

    fun recent(): List<Pair<String, Map<String, String>>> = log.toList()
}

object Track {
    const val funnelLevels = 100

    fun sampled(level: Int): Boolean = level <= funnelLevels || level % 10 == 0

    fun levelStarted(level: Int, tier: String) {
        if (!sampled(level)) return
        Analytics.signal("Level.started", mapOf("level" to "$level", "tier" to tier))
    }

    fun levelCompleted(level: Int, seconds: Int, needles: Int, tangles: Int, flawless: Boolean) {
        if (!sampled(level)) return
        Analytics.signal(
            "Level.completed",
            mapOf(
                "level" to "$level", "seconds" to "$seconds", "needles" to "$needles",
                "tangles" to "$tangles", "flawless" to if (flawless) "yes" else "no",
            ),
        )
    }

    fun tangled(level: Int?, spoolsLeft: Int) {
        val n = level ?: return
        if (!sampled(n)) return
        Analytics.signal("Level.tangled", mapOf("level" to "$n", "spoolsLeft" to "$spoolsLeft"))
    }

    fun undo(level: Int?, holes: Int) {
        val n = level ?: return
        if (!sampled(n)) return
        Analytics.signal("Board.undo", mapOf("level" to "$n", "holes" to "$holes"))
    }

    fun needleUsed(level: Int?) {
        val n = level ?: return
        if (!sampled(n)) return
        Analytics.signal("Needle.used", mapOf("level" to "$n"))
    }

    fun needleBoxEmpty(level: Int?) {
        Analytics.signal("Needle.boxEmpty", mapOf("level" to (level?.toString() ?: "daily")))
    }

    fun freeNeedleBox(left: Int) {
        Analytics.signal("Needle.freeBox", mapOf("left" to "$left"))
    }

    fun dailyLate(seconds: Int, needles: Int) {
        Analytics.signal("Daily.late", mapOf("seconds" to "$seconds", "needles" to "$needles"))
    }

    fun dailyCompleted(seconds: Int, needles: Int, streak: Int) {
        Analytics.signal("Daily.completed", mapOf("seconds" to "$seconds", "needles" to "$needles", "streak" to "$streak"))
    }

    fun chapterCompleted(chapter: Int) {
        Analytics.signal("Chapter.completed", mapOf("chapter" to "$chapter"))
    }

    fun memoryViewed(chapter: Int, skipped: Boolean) {
        Analytics.signal("Memory.viewed", mapOf("chapter" to "$chapter", "skipped" to if (skipped) "true" else "false"))
    }

    fun rewardedAd(reward: String, result: String) {
        Analytics.signal("Ad.rewarded", mapOf("reward" to reward, "result" to result))
    }

    fun interstitial(level: Int, result: String) {
        if (!sampled(level)) return
        Analytics.signal("Ad.interstitial", mapOf("level" to "$level", "result" to result))
    }

    fun needlePack(step: String, pack: String) {
        Analytics.signal("Purchase.needles", mapOf("step" to step, "pack" to pack))
    }

    fun noAds(step: String, source: String? = null) {
        val params = mutableMapOf("step" to step)
        if (source != null) params["source"] = source
        Analytics.signal("Purchase.noAds", params)
    }

    fun collectionOpened(tab: String, owned: Int) {
        Analytics.signal("Collection.opened", mapOf("tab" to tab, "owned" to "$owned"))
    }

    fun badgeEarned(id: String) {
        Analytics.signal(
            "Badge.earned",
            mapOf("badge" to id, "secret" to if (Badges.find(id)?.isSecret == true) "true" else "false"),
        )
    }

    fun badgesBackfilled(count: Int) {
        Analytics.signal("Badge.backfilled", mapOf("count" to "$count"))
    }

    fun reminderAnswered(accepted: Boolean) {
        Analytics.signal("Reminder.answered", mapOf("accepted" to if (accepted) "true" else "false"))
    }
}
