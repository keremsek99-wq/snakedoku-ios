package com.keremsekerci.purl

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.keremsekerci.purl.services.Reminders
import com.keremsekerci.purl.ui.PurlRoot

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val app = application as PurlApp
        Reminders.recordVisit()
        val openDaily = intent?.getStringExtra("route") == "daily"
        app.ads.prepare(this)
        setContent {
            PurlRoot(app.progress, app.packs, app.ads, app.billing, openDaily)
        }
    }

    override fun onStop() {
        super.onStop()
        val app = application as PurlApp
        com.keremsekerci.purl.services.ReminderScheduler(this).reschedule(app.progress)
    }
}
