package com.keremsekerci.purl

import android.app.Application
import com.keremsekerci.purl.core.PackStore
import com.keremsekerci.purl.core.ProgressStore
import com.keremsekerci.purl.services.AdsController
import com.keremsekerci.purl.services.Analytics
import com.keremsekerci.purl.services.BillingStore
import com.keremsekerci.purl.services.NoAdsOffer
import com.keremsekerci.purl.services.ReminderScheduler
import com.keremsekerci.purl.services.Reminders
import com.keremsekerci.purl.services.ReviewMoments
import com.keremsekerci.purl.services.SharedPrefsStore
import java.io.File

class PurlApp : Application() {
    lateinit var packs: PackStore
        private set
    lateinit var progress: ProgressStore
        private set
    lateinit var ads: AdsController
        private set
    lateinit var billing: BillingStore
        private set

    override fun onCreate() {
        super.onCreate()
        val prefs = SharedPrefsStore(getSharedPreferences("purl", MODE_PRIVATE))
        NoAdsOffer.prefs = prefs
        Reminders.prefs = prefs
        ReviewMoments.prefs = prefs
        Analytics.appId = BuildConfig.TELEMETRY_APP_ID
        Analytics.start()
        packs = PackStore.decode(
            assets.open("levels.json").bufferedReader().readText(),
            assets.open("daily.json").bufferedReader().readText(),
        )
        progress = ProgressStore(File(filesDir, "progress.json"))
        ads = AdsController(this)
        billing = BillingStore(this, { progress }, prefs)
        billing.start()
        ReminderScheduler(this).reschedule(progress)
    }
}
