package com.keremsekerci.purl.services

import java.time.Instant

/**
 * When interstitials may show. Kept free of the ad SDK so it can be tested.
 * An interstitial comes after a solved level, before its patch card, from level 11 on,
 * at most once every two levels and two minutes.
 */
object AdPolicy {
    const val firstInterstitialLevel = 11
    const val interstitialGapSeconds = 120L
    const val levelsBetweenInterstitials = 2
    const val adLifetimeSeconds = 55 * 60L
    const val noAdsOfferAfter = 3

    fun interstitialAllowed(level: Int, noAds: Boolean, secondsSinceLast: Long, levelsSinceLast: Int): Boolean =
        !noAds && level >= firstInterstitialLevel && secondsSinceLast >= interstitialGapSeconds &&
            levelsSinceLast >= levelsBetweenInterstitials

    fun preloadsInterstitial(level: Int, noAds: Boolean): Boolean =
        !noAds && level >= firstInterstitialLevel - 1

    fun isFresh(loadedAt: Instant, now: Instant = Instant.now()): Boolean =
        now.epochSecond - loadedAt.epochSecond < adLifetimeSeconds

    /** iOS App Tracking Transparency. Android uses UMP instead; the rules stay so the policy is the same. */
    enum class TrackingConsent { notDetermined, denied, authorized }

    fun mayStartAds(tracking: TrackingConsent): Boolean = tracking != TrackingConsent.notDetermined

    fun allowsPersonalizedAds(tracking: TrackingConsent): Boolean = tracking == TrackingConsent.authorized
}

/** The one-time "Remove ads" card, shown after the player's third interstitial. */
object NoAdsOffer {
    private const val seenKey = "interstitialsSeen"
    private const val offeredKey = "noAdsOffered"
    var prefs: KeyValueStore = MemoryStore()

    val interstitialsSeen: Int get() = prefs.getInt(seenKey, 0)

    fun countInterstitial() {
        prefs.setInt(seenKey, interstitialsSeen + 1)
    }

    val isDue: Boolean
        get() = !prefs.getBoolean(offeredKey) && interstitialsSeen >= AdPolicy.noAdsOfferAfter

    fun markOffered() {
        prefs.setBoolean(offeredKey, true)
    }
}

interface KeyValueStore {
    fun getBoolean(key: String, default: Boolean = false): Boolean
    fun setBoolean(key: String, value: Boolean)
    fun getInt(key: String, default: Int = 0): Int
    fun setInt(key: String, value: Int)
    fun getString(key: String): String?
    fun setString(key: String, value: String?)
    fun getIntList(key: String): List<Int>
    fun setIntList(key: String, value: List<Int>)
    fun remove(key: String)
}

class MemoryStore : KeyValueStore {
    private val booleans = HashMap<String, Boolean>()
    private val ints = HashMap<String, Int>()
    private val strings = HashMap<String, String?>()
    private val lists = HashMap<String, List<Int>>()

    override fun getBoolean(key: String, default: Boolean) = booleans[key] ?: default
    override fun setBoolean(key: String, value: Boolean) { booleans[key] = value }
    override fun getInt(key: String, default: Int) = ints[key] ?: default
    override fun setInt(key: String, value: Int) { ints[key] = value }
    override fun getString(key: String) = strings[key]
    override fun setString(key: String, value: String?) { strings[key] = value }
    override fun getIntList(key: String) = lists[key] ?: emptyList()
    override fun setIntList(key: String, value: List<Int>) { lists[key] = value }
    override fun remove(key: String) {
        booleans.remove(key); ints.remove(key); strings.remove(key); lists.remove(key)
    }
}
