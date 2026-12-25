package com.keremsekerci.purl.services

import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import com.android.billingclient.api.AcknowledgePurchaseParams
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.ConsumeParams
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.RequestConfiguration
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import com.keremsekerci.purl.BuildConfig
import com.keremsekerci.purl.MainActivity
import com.keremsekerci.purl.R
import com.keremsekerci.purl.core.L10nIndex
import com.keremsekerci.purl.core.ProgressStore
import java.time.Instant

class SharedPrefsStore(private val prefs: SharedPreferences) : KeyValueStore {
    override fun getBoolean(key: String, default: Boolean) = prefs.getBoolean(key, default)
    override fun setBoolean(key: String, value: Boolean) { prefs.edit().putBoolean(key, value).apply() }
    override fun getInt(key: String, default: Int) = prefs.getInt(key, default)
    override fun setInt(key: String, value: Int) { prefs.edit().putInt(key, value).apply() }
    override fun getString(key: String) = if (prefs.contains(key)) prefs.getString(key, null) else null
    override fun setString(key: String, value: String?) { prefs.edit().putString(key, value).apply() }
    override fun getIntList(key: String): List<Int> =
        prefs.getString(key, null)?.split(",")?.mapNotNull { it.toIntOrNull() } ?: emptyList()
    override fun setIntList(key: String, value: List<Int>) {
        prefs.edit().putString(key, value.joinToString(",")).apply()
    }
    override fun remove(key: String) { prefs.edit().remove(key).apply() }
}

/**
 * AdMob with UMP consent before the SDK starts. Placements match iOS Ads.swift:
 * rewarded ads refill the needle box; interstitials sit between levels from level 11,
 * at most one every two levels and 120 seconds, never for No Ads owners.
 * ATT does not exist on Android; UMP is the consent step. Test unit ids come from BuildConfig.
 */
class AdsController(context: Context) {
    enum class RewardedResult { earned, closed, unavailable }

    private val appContext = context.applicationContext
    private var consent: ConsentInformation? = null
    private var rewarded: RewardedAd? = null
    private var interstitial: InterstitialAd? = null
    private var rewardedLoadedAt: Instant = Instant.EPOCH
    private var interstitialLoadedAt: Instant = Instant.EPOCH
    private var started = false
    private var consentReady = false
    private var interstitialWanted = false
    private var lastFullScreen = Instant.now()
    private var levelsSinceInterstitial = 0
    var rewardedReady: Boolean = false
        private set
    var gameOnScreen: Boolean = false
    var onChanged: () -> Unit = {}

    val configured: Boolean get() = BuildConfig.ADMOB_REWARDED.isNotBlank()

    fun prepare(activity: Activity) {
        if (!configured || started) return
        try {
            prepareUnsafe(activity)
        } catch (_: Throwable) {
            // Play services or UMP missing: the puzzle still runs, ads stay off.
        }
    }

    private fun prepareUnsafe(activity: Activity) {
        val info = consent ?: UserMessagingPlatform.getConsentInformation(appContext).also { consent = it }
        val params = ConsentRequestParameters.Builder().build()
        info.requestConsentInfoUpdate(
            activity,
            params,
            {
                UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) {
                    consentReady = true
                    startIfAllowed(activity)
                }
            },
            {
                consentReady = false
                onChanged()
            },
        )
    }

    private fun startIfAllowed(activity: Activity) {
        if (started || consent?.canRequestAds() != true) return
        started = true
        val config = RequestConfiguration.Builder()
            .setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G)
            .build()
        MobileAds.setRequestConfiguration(config)
        MobileAds.initialize(activity) {
            loadRewarded(activity)
            loadInterstitial(activity)
        }
    }

    fun levelOpened(activity: Activity, level: Int, noAds: Boolean) {
        interstitialWanted = AdPolicy.preloadsInterstitial(level, noAds)
        if (!interstitialWanted) interstitial = null
        refreshIfStale(activity)
        if (interstitialWanted) loadInterstitial(activity)
    }

    private fun refreshIfStale(activity: Activity) {
        if (rewarded != null && !AdPolicy.isFresh(rewardedLoadedAt)) {
            rewarded = null
            rewardedReady = false
            loadRewarded(activity)
        }
        if (interstitial != null && !AdPolicy.isFresh(interstitialLoadedAt)) {
            interstitial = null
            loadInterstitial(activity)
        }
    }

    private fun request(): AdRequest = AdRequest.Builder().build()

    private fun loadRewarded(activity: Activity) {
        if (!started || rewarded != null || BuildConfig.ADMOB_REWARDED.isEmpty()) return
        RewardedAd.load(activity, BuildConfig.ADMOB_REWARDED, request(), object : RewardedAdLoadCallback() {
            override fun onAdLoaded(ad: RewardedAd) {
                rewarded = ad
                rewardedLoadedAt = Instant.now()
                rewardedReady = true
                onChanged()
            }
            override fun onAdFailedToLoad(error: LoadAdError) {
                rewardedReady = false
                onChanged()
            }
        })
    }

    private fun loadInterstitial(activity: Activity) {
        if (!started || !interstitialWanted || interstitial != null || BuildConfig.ADMOB_INTERSTITIAL.isEmpty()) return
        InterstitialAd.load(activity, BuildConfig.ADMOB_INTERSTITIAL, request(), object : InterstitialAdLoadCallback() {
            override fun onAdLoaded(ad: InterstitialAd) {
                interstitial = ad
                interstitialLoadedAt = Instant.now()
            }
            override fun onAdFailedToLoad(error: LoadAdError) {
                interstitial = null
            }
        })
    }

    fun showRewarded(activity: Activity, completion: (RewardedResult) -> Unit) {
        val ad = rewarded
        if (ad == null) {
            completion(RewardedResult.unavailable)
            loadRewarded(activity)
            return
        }
        var earned = false
        ad.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() {
                rewarded = null
                rewardedReady = false
                lastFullScreen = Instant.now()
                completion(if (earned) RewardedResult.earned else RewardedResult.closed)
                loadRewarded(activity)
                onChanged()
            }
            override fun onAdFailedToShowFullScreenContent(error: com.google.android.gms.ads.AdError) {
                rewarded = null
                rewardedReady = false
                completion(RewardedResult.unavailable)
                loadRewarded(activity)
            }
        }
        ad.show(activity) { earned = true }
    }

    fun interstitialThen(activity: Activity, level: Int, noAds: Boolean, next: () -> Unit) {
        levelsSinceInterstitial += 1
        val since = Instant.now().epochSecond - lastFullScreen.epochSecond
        if (!AdPolicy.interstitialAllowed(level, noAds, since, levelsSinceInterstitial) || !gameOnScreen) {
            next()
            return
        }
        val ad = interstitial
        if (ad == null) {
            if (configured && started) Track.interstitial(level, "unavailable")
            next()
            return
        }
        Track.interstitial(level, "shown")
        NoAdsOffer.countInterstitial()
        ad.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() {
                interstitial = null
                lastFullScreen = Instant.now()
                levelsSinceInterstitial = 0
                next()
                loadInterstitial(activity)
            }
            override fun onAdFailedToShowFullScreenContent(error: com.google.android.gms.ads.AdError) {
                interstitial = null
                next()
            }
        }
        ad.show(activity)
    }

    fun openPrivacyChoices(activity: Activity) {
        UserMessagingPlatform.showPrivacyOptionsForm(activity) { }
    }
}

/**
 * Play Billing: non-consumable No Ads and consumable needle packs.
 * No Ads is acknowledged. Needle packs are consumed after the needles are delivered once.
 */
class BillingStore(
    context: Context,
    private val progress: () -> ProgressStore?,
    private val prefs: KeyValueStore,
) : PurchasesUpdatedListener {
    private val appContext = context.applicationContext
    var noAds: Boolean = prefs.getBoolean(OWNED, false)
        private set
    var busy: Boolean = false
        private set
    var message: String? = null
    var priceText: String? = null
        private set
    var needlePrices: Map<String, String> = emptyMap()
        private set
    var buyingPack: NeedlePack? = null
        private set
    var onChanged: () -> Unit = {}

    private val client: BillingClient = BillingClient.newBuilder(context)
        .setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .build()
    private val details = HashMap<String, ProductDetails>()

    fun start() {
        try {
            startUnsafe()
        } catch (_: Throwable) {
            // No Play Store on this device. Purchases stay unavailable.
        }
    }

    private fun startUnsafe() {
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) {
                    queryProducts()
                    restoreOwned(silent = true)
                }
            }
            override fun onBillingServiceDisconnected() {}
        })
    }

    private fun queryProducts() {
        val products = Products.allIds.map { id ->
            QueryProductDetailsParams.Product.newBuilder()
                .setProductId(id)
                .setProductType(BillingClient.ProductType.INAPP)
                .build()
        }
        val params = QueryProductDetailsParams.newBuilder().setProductList(products).build()
        client.queryProductDetailsAsync(params) { _, list ->
            for (item in list) details[item.productId] = item
            priceText = details[Products.NO_ADS]?.oneTimePurchaseOfferDetails?.formattedPrice
            needlePrices = NeedlePack.entries.mapNotNull { pack ->
                details[pack.productId]?.oneTimePurchaseOfferDetails?.formattedPrice?.let { pack.productId to it }
            }.toMap()
            onChanged()
        }
    }

    fun buyNoAds(activity: Activity) {
        val item = details[Products.NO_ADS]
        if (item == null) {
            message = "The Play Store can't be reached right now. Try again in a moment."
            onChanged()
            return
        }
        launch(activity, item, null)
    }

    fun buy(activity: Activity, pack: NeedlePack) {
        val item = details[pack.productId]
        if (item == null) {
            message = "The Play Store can't be reached right now. Try again in a moment."
            onChanged()
            return
        }
        Track.needlePack("tapped", pack.signal)
        buyingPack = pack
        onChanged()
        launch(activity, item, pack)
    }

    private fun launch(activity: Activity, item: ProductDetails, pack: NeedlePack?) {
        message = null
        busy = pack == null
        val flow = BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(
                listOf(BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(item).build()),
            ).build()
        client.launchBillingFlow(activity, flow)
        onChanged()
    }

    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        busy = false
        buyingPack = null
        if (result.responseCode == BillingClient.BillingResponseCode.OK && purchases != null) {
            purchases.forEach { deliver(it) }
        } else if (result.responseCode != BillingClient.BillingResponseCode.USER_CANCELED &&
            result.responseCode != BillingClient.BillingResponseCode.OK
        ) {
            message = "The purchase didn't go through. Nothing was charged."
        }
        onChanged()
    }

    fun restore() {
        busy = true
        message = null
        onChanged()
        restoreOwned(silent = false)
    }

    private fun restoreOwned(silent: Boolean) {
        val params = QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build()
        client.queryPurchasesAsync(params) { result, purchases ->
            if (result.responseCode == BillingClient.BillingResponseCode.OK) {
                var owned = false
                for (purchase in purchases) {
                    if (purchase.purchaseState == Purchase.PurchaseState.PURCHASED) deliver(purchase)
                    if (purchase.products.contains(Products.NO_ADS) && purchase.purchaseState == Purchase.PurchaseState.PURCHASED) {
                        owned = true
                    }
                }
                setOwned(owned)
                if (!silent) {
                    Track.noAds(if (noAds) "restored" else "notFound")
                    message = if (noAds) {
                        appContext.getString(L10nIndex.ids.getValue("Ads are off on this device."))
                    } else {
                        appContext.getString(R.string.no_ads_restore_none)
                    }
                }
            }
            busy = false
            onChanged()
        }
    }

    private fun deliver(purchase: Purchase) {
        if (purchase.purchaseState != Purchase.PurchaseState.PURCHASED) return
        val progress = progress() ?: return
        for (id in purchase.products) {
            val pack = NeedlePack.fromId(id)
            if (pack != null) {
                val token = purchase.purchaseToken
                if (progress.addPurchasedNeedles(pack.needles, token)) Track.needlePack("bought", pack.signal)
                client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build()) { _, _ -> }
            } else if (id == Products.NO_ADS) {
                setOwned(true)
                if (!purchase.isAcknowledged) {
                    val ack = AcknowledgePurchaseParams.newBuilder().setPurchaseToken(purchase.purchaseToken).build()
                    client.acknowledgePurchase(ack) { }
                    Track.noAds("bought")
                }
            }
        }
    }

    private fun setOwned(owned: Boolean) {
        noAds = owned
        prefs.setBoolean(OWNED, owned)
    }

    val removeAdsTitle: String get() = priceText?.let { "Remove ads · $it" } ?: "Remove ads"

    companion object {
        private const val OWNED = "noAdsOwned"
    }
}

class ReminderScheduler(private val context: Context) {
    private val channel = "purl.daily"

    fun ensureChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = context.getSystemService(NotificationManager::class.java)
        val created = NotificationChannel(channel, "Daily patch", NotificationManager.IMPORTANCE_DEFAULT)
        manager.createNotificationChannel(created)
    }

    fun reschedule(progress: ProgressStore) {
        if (!Reminders.isOn) return
        ensureChannel()
        val alarm = context.getSystemService(AlarmManager::class.java)
        val plans = Reminders.plan(Reminders.context(progress), Instant.now(), Reminders.preferredHour(Reminders.prefs.getIntList(Reminders.hoursKey)))
        plans.forEachIndexed { index, plan ->
            val intent = Intent(context, ReminderReceiver::class.java).putExtra("kind", plan.kind.name)
            val pending = PendingIntent.getBroadcast(
                context, index, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val trigger = plan.date.toEpochMilli()
            if (trigger <= System.currentTimeMillis()) return@forEachIndexed
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
        }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        ReminderScheduler(context).ensureChannel()
        val open = Intent(context, MainActivity::class.java).putExtra("route", "daily")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val pending = PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val text = Reminders.copy(Reminders.Kind.daily, Reminders.Context(), Instant.now())
        val notification = androidx.core.app.NotificationCompat.Builder(context, "purl.daily")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(text.first)
            .setContentText(text.second)
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        androidx.core.app.NotificationManagerCompat.from(context).notify(42, notification)
    }
}
