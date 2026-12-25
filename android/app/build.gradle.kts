import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

val admob = Properties().apply {
    val file = rootProject.file("admob.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun admobValue(key: String, release: Boolean): String {
    val override = if (release) admob.getProperty("$key.release").orEmpty().trim() else ""
    val fallback = admob.getProperty(key).orEmpty().trim()
    return override.ifEmpty { fallback }
}

fun quoted(value: String): String = "\"${value.replace("\\", "\\\\").replace("\"", "\\\"")}\""

android {
    namespace = "com.keremsekerci.purl"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.keremsekerci.purl"
        minSdk = 24
        targetSdk = 36
        versionCode = 1
        versionName = "1.3.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        manifestPlaceholders["admobAppId"] = admobValue("admob.appId", release = false)
        buildConfigField("String", "ADMOB_REWARDED", quoted(admobValue("admob.rewardedUnit", false)))
        buildConfigField("String", "ADMOB_INTERSTITIAL", quoted(admobValue("admob.interstitialUnit", false)))
        buildConfigField("String", "TELEMETRY_APP_ID", quoted(admob.getProperty("telemetrydeck.appId").orEmpty().trim()))
    }

    signingConfigs {
        val keystorePath = System.getenv("ANDROID_KEYSTORE_FILE")
        val keystore = keystorePath?.let { file(it) }
        if (keystore != null && keystore.exists()) {
            create("release") {
                storeFile = keystore
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")
                keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        debug {
            manifestPlaceholders["admobAppId"] = admobValue("admob.appId", release = false)
            buildConfigField("String", "ADMOB_REWARDED", quoted(admobValue("admob.rewardedUnit", false)))
            buildConfigField("String", "ADMOB_INTERSTITIAL", quoted(admobValue("admob.interstitialUnit", false)))
        }
        release {
            val signed = signingConfigs.findByName("release")
            signingConfig = signed ?: signingConfigs.getByName("debug")
            isMinifyEnabled = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            manifestPlaceholders["admobAppId"] = admobValue("admob.appId", release = true)
            buildConfigField("String", "ADMOB_REWARDED", quoted(admobValue("admob.rewardedUnit", true)))
            buildConfigField("String", "ADMOB_INTERSTITIAL", quoted(admobValue("admob.interstitialUnit", true)))
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    testOptions {
        unitTests.isReturnDefaultValues = true
        unitTests.all {
            it.systemProperty("purl.tests", "true")
        }
    }
    packaging {
        resources.excludes += setOf("META-INF/DEPENDENCIES", "META-INF/LICENSE*", "META-INF/NOTICE*")
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2025.01.01")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.ui:ui-tooling-preview")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.activity:activity-compose:1.10.0")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.8.0")
    implementation("com.google.android.gms:play-services-ads:23.6.0")
    implementation("com.google.android.ump:user-messaging-platform:3.1.0")
    implementation("com.android.billingclient:billing-ktx:7.1.1")
    implementation("com.google.android.play:review-ktx:2.0.2")
    debugImplementation("androidx.compose.ui:ui-tooling")
    testImplementation("junit:junit:4.13.2")
}
