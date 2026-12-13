package com.keremsekerci.purl.ui

import android.app.Activity
import android.content.Intent
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.ui.res.stringResource
import com.keremsekerci.purl.R
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.keremsekerci.purl.core.PackStore
import com.keremsekerci.purl.core.ProgressStore
import com.keremsekerci.purl.core.PurlTime
import com.keremsekerci.purl.core.t
import com.keremsekerci.purl.core.tf
import com.keremsekerci.purl.services.AdPolicy
import com.keremsekerci.purl.services.AdsController
import com.keremsekerci.purl.services.AppLinks
import com.keremsekerci.purl.services.BillingStore
import com.keremsekerci.purl.services.NeedlePack
import com.keremsekerci.purl.services.NoAdsOffer
import com.keremsekerci.purl.services.PlayGames
import com.keremsekerci.purl.services.PurlMood
import com.google.android.play.core.review.ReviewManagerFactory
import com.keremsekerci.purl.services.Reminders
import com.keremsekerci.purl.services.ReviewMoments
import com.keremsekerci.purl.services.Track
import com.keremsekerci.purl.story.Badges
import com.keremsekerci.purl.story.Chapter
import com.keremsekerci.purl.story.Memories
import com.keremsekerci.purl.story.MonthQuilt
import com.keremsekerci.purl.story.PatchDesign
import com.keremsekerci.purl.story.Prologue
import com.keremsekerci.purl.story.SewingBox
import com.keremsekerci.purl.story.SewingItem
import com.keremsekerci.purl.story.SewingSlot
import com.keremsekerci.purl.story.Yarn
import java.time.Instant
import kotlinx.coroutines.delay

sealed class Route {
    data object Home : Route()
    data class Level(val n: Int) : Route()
    data class Daily(val key: String) : Route()
    data object Album : Route()
    data class Threads(val tab: String) : Route()
    data object NoAds : Route()
    data object Settings : Route()
    data object HowTo : Route()
    data object NeedleShop : Route()
}

@Composable
fun PurlRoot(
    progress: ProgressStore,
    packs: PackStore,
    ads: AdsController,
    billing: BillingStore,
    openDaily: Boolean,
) {
    val context = LocalContext.current
    var stack by remember { mutableStateOf(listOf<Route>(Route.Home)) }
    var prologue by remember { mutableStateOf(!progress.data.seenPrologue) }
    var tick by remember { mutableIntStateOf(0) }
    LaunchedEffect(progress) {
        progress.observe { tick++ }
    }
    LaunchedEffect(openDaily) {
        if (openDaily && progress.data.seenPrologue) stack = listOf(Route.Home, Route.Daily(PurlTime.dayKey(Instant.now())))
    }
    tick.let { }
    val route = stack.last()
    Box(Modifier.fillMaxSize().background(PurlColors.paper)) {
        when (route) {
            Route.Home -> HomeScreen(progress, packs, onRoute = { stack = stack + it }, onSettings = { stack = stack + Route.Settings })
            is Route.Level -> GameScreen(progress, packs, ads, billing, dailyKey = null, level = route.n, onHome = { stack = listOf(Route.Home) }, onNoAds = { stack = stack + Route.NoAds })
            is Route.Daily -> GameScreen(progress, packs, ads, billing, dailyKey = route.key, level = 1, onHome = { stack = listOf(Route.Home) }, onNoAds = { stack = stack + Route.NoAds })
            Route.Album -> AlbumScreen(progress, packs, onBack = { stack = stack.dropLast(1) }, onDay = { stack = stack + Route.Daily(it) })
            is Route.Threads -> ThreadsScreen(progress, route.tab, onBack = { stack = stack.dropLast(1) })
            Route.NoAds -> NoAdsScreen(billing, "settings", onBack = { stack = stack.dropLast(1) })
            Route.Settings -> SettingsScreen(progress, billing, ads, onBack = { stack = stack.dropLast(1) },
                onStory = { prologue = true }, onNoAds = { stack = stack + Route.NoAds }, onHow = { stack = stack + Route.HowTo },
                onNeedles = { stack = stack + Route.NeedleShop }, onThreads = { stack = stack + Route.Threads("threads") })
            Route.HowTo -> HowToScreen { stack = stack.dropLast(1) }
            Route.NeedleShop -> NeedleShopScreen(billing) { stack = stack.dropLast(1) }
        }
        if (prologue) {
            PrologueScreen {
                val first = !progress.data.seenPrologue
                progress.markPrologueSeen()
                prologue = false
                if (first) stack = listOf(Route.Home, Route.Level(progress.data.level))
            }
        }
        val badge = progress.newBadges.firstOrNull()
        if (badge != null && !prologue) {
            Text(
                context.t(badge.title),
                modifier = Modifier.align(Alignment.TopCenter).padding(top = 28.dp).clip(RoundedCornerShape(16.dp)).background(PurlColors.card).padding(12.dp),
                color = PurlColors.ink, fontWeight = FontWeight.Bold,
            )
            LaunchedEffect(badge.id) {
                delay(1600)
                progress.consumeBadgeToast()
            }
        }
    }
}

@Composable
private fun HomeScreen(progress: ProgressStore, packs: PackStore, onRoute: (Route) -> Unit, onSettings: () -> Unit) {
    val context = LocalContext.current
    val chapter = Chapter.fromLevel(progress.data.level)
    val today = PurlTime.dayKey(Instant.now())
    val result = progress.result(today)
    val streak = progress.streak()
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(context.t("Settings"), modifier = Modifier.clickable(onClick = onSettings), color = PurlColors.quiet, fontWeight = FontWeight.Bold)
            Spacer(Modifier.weight(1f))
            Text("Purl", fontFamily = FontFamily.Serif, fontWeight = FontWeight.Bold, fontSize = 30.sp, color = PurlColors.yarnDark)
            Spacer(Modifier.weight(1f))
            Spacer(Modifier.size(48.dp))
        }
        Spacer(Modifier.height(12.dp))
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(PurlColors.card).border(1.5.dp, PurlColors.grid, RoundedCornerShape(16.dp)).clickable { onRoute(Route.Daily(today)) }.padding(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(46.dp).clip(RoundedCornerShape(8.dp)).background(if (result == null) PurlColors.blush else PurlColors.sage))
            Column(Modifier.padding(start = 12.dp).weight(1f)) {
                Text(context.t("Today's patch").uppercase(), color = PurlColors.quiet, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                Text(if (result != null) context.tf("Stitched in %@", clock(result.seconds)) else context.t(packs.daily(today)?.tier?.labelKey ?: "Easy"), color = PurlColors.ink, fontWeight = FontWeight.ExtraBold, fontSize = 16.sp)
                Text(if (streak > 0) context.tf("%lld-day streak", streak) else context.t("A new puzzle every day"), color = PurlColors.quiet, fontSize = 12.sp)
            }
            Text(if (result == null) context.t("Play") else "✓", color = if (result == null) Color.White else PurlColors.sewn, modifier = if (result == null) Modifier.clip(RoundedCornerShape(20.dp)).background(PurlColors.yarn).padding(horizontal = 14.dp, vertical = 8.dp) else Modifier, fontWeight = FontWeight.Bold)
        }
        Spacer(Modifier.height(18.dp))
        Text(context.tf("Chapter %lld", chapter.number).uppercase(), color = PurlColors.quiet, fontSize = 13.sp, fontWeight = FontWeight.Bold)
        Text(context.t(chapter.title()), fontFamily = FontFamily.Serif, fontSize = 28.sp, fontWeight = FontWeight.Bold, color = PurlColors.ink)
        Spacer(Modifier.height(12.dp))
        QuiltGrid(chapter, progress.data.level, progress.data.flawless, packs)
        val stitched = (progress.data.level - chapter.firstLevel).coerceIn(0, Chapter.SIZE)
        Text(context.tf("%lld of %lld patches", stitched, Chapter.SIZE), color = PurlColors.quiet, modifier = Modifier.padding(top = 10.dp))
        if (!progress.waitingInBox.isEmpty) {
            Text(context.t("New: Nine's sewing box"), color = PurlColors.quiet, fontSize = 12.sp, modifier = Modifier.padding(top = 8.dp))
            Text(context.tf("%lld pieces are waiting for you", progress.waitingInBox.items.size), fontWeight = FontWeight.Bold)
        }
        Spacer(Modifier.height(16.dp))
        PrimaryButton(context.tf("Stitch · Level %lld", progress.data.level)) { onRoute(Route.Level(progress.data.level)) }
        Spacer(Modifier.height(12.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Box(Modifier.weight(1f)) { SecondaryButton(context.t("Album")) { onRoute(Route.Album) } }
            Box(Modifier.weight(1f)) { SecondaryButton(context.t("Sewing box")) { onRoute(Route.Threads(if (progress.unseenBadges.isNotEmpty() && progress.unseenSewing.isEmpty()) "pins" else "threads")) } }
        }
        Text(context.t("Düğüm, napping"), color = PurlColors.quiet, modifier = Modifier.padding(top = 16.dp).clickable { progress.petKitten() }, fontSize = 13.sp)
    }
}

@Composable
private fun QuiltGrid(chapter: Chapter, nextLevel: Int, flawless: Set<Int>, packs: PackStore) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(PurlColors.linenDeep).padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        for (row in 0 until 6) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
                for (col in 0 until 4) {
                    val level = chapter.firstLevel + row * 4 + col
                    val done = level < nextLevel
                    val current = level == nextLevel
                    val design = if (done) PatchDesign.forLevel(level, packs) else null
                    val color = when {
                        design != null -> hex(design.colors.first())
                        current -> PurlColors.blush
                        else -> PurlColors.linen
                    }
                    Box(
                        Modifier.weight(1f).height(42.dp).clip(RoundedCornerShape(6.dp)).background(color).border(if (flawless.contains(level)) 2.dp else 1.dp, if (flawless.contains(level)) PurlColors.button else PurlColors.dash, RoundedCornerShape(6.dp)),
                        contentAlignment = Alignment.Center,
                    ) {
                        if (current) Text("$level", color = PurlColors.yarnDark, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

@Composable
internal fun ScreenshotHost(
    kind: String,
    progress: ProgressStore,
    packs: PackStore,
    ads: AdsController,
    billing: BillingStore,
) {
    when (kind) {
        "home" -> HomeScreen(progress, packs, onRoute = {}, onSettings = {})
        "game" -> GameScreen(progress, packs, ads, billing, null, progress.data.level, {}, {}, startSolved = false)
        else -> GameScreen(progress, packs, ads, billing, null, progress.data.level, {}, {}, startSolved = true)
    }
}

@Composable
private fun GameScreen(
    progress: ProgressStore,
    packs: PackStore,
    ads: AdsController,
    billing: BillingStore,
    dailyKey: String?,
    level: Int,
    onHome: () -> Unit,
    onNoAds: () -> Unit,
    startSolved: Boolean = false,
) {
    val context = LocalContext.current
    val activity = context as Activity
    val session = remember(dailyKey, level) { GameSession(progress, packs, dailyKey, level) }
    val rev = session.revision
    LaunchedEffect(session) {
        session.prepare()
        ads.gameOnScreen = true
        if (startSolved) session.debugSolve()
        if (dailyKey == null) ads.levelOpened(activity, level, billing.noAds)
    }
    LaunchedEffect(session.mood, rev) {
        if (session.mood == PurlMood.tangled) {
            delay(800)
            session.finishTangleRewind()
        }
    }
    LaunchedEffect(session.flashCell) {
        if (session.flashCell != null) {
            delay(350)
            session.clearFlash()
        }
    }
    LaunchedEffect(session.showCompact) {
        if (session.showCompact && ReviewMoments.shouldAskAfterLevel(session.levelNumber, session.flawless)) {
            val manager = ReviewManagerFactory.create(context)
            manager.requestReviewFlow().addOnSuccessListener { info ->
                manager.launchReviewFlow(activity, info)
            }
        }
    }
    LaunchedEffect(session.showChapter) {
        if (session.showChapter && ReviewMoments.shouldAskAfterChapter(session.chapter.number)) {
            val manager = ReviewManagerFactory.create(context)
            manager.requestReviewFlow().addOnSuccessListener { info ->
                manager.launchReviewFlow(activity, info)
            }
        }
    }
    LaunchedEffect(session.finalSeconds) {
        if (session.finalSeconds != null && !session.showPatch && !session.showCompact) {
            delay(50)
            session.updateReveal(1f)
            delay(1600)
            if (!Chapter.isLastPatch(session.levelNumber) && dailyKey == null) {
                ads.interstitialThen(activity, session.levelNumber, billing.noAds) {
                    session.showCardAfterTune(billing.noAds, NoAdsOffer.isDue)
                }
            } else {
                session.showCardAfterTune(billing.noAds, NoAdsOffer.isDue)
            }
        }
    }
    val buttons = progress.equipped(SewingSlot.buttons)
    Column(Modifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(context.t("Home"), modifier = Modifier.clickable {
                ads.gameOnScreen = false
                onHome()
            }, fontWeight = FontWeight.Bold, color = PurlColors.ink)
            Spacer(Modifier.weight(1f))
            Text(if (dailyKey != null) context.t(if (session.isLateDaily) "Daily patch" else "Today's patch") else context.tf("Level %lld", session.levelNumber), fontWeight = FontWeight.ExtraBold, fontSize = 20.sp)
            Spacer(Modifier.weight(1f))
            if (dailyKey == null) Text("●".repeat(session.spools) + "○".repeat(3 - session.spools), color = PurlColors.yarn)
            else Text(clock(session.finalSeconds ?: 0), fontWeight = FontWeight.Bold)
        }
        Text(
            if (dailyKey != null) PurlTime.displayDay(dailyKey) else context.tf("%@ · Patch %lld of %lld", context.t(session.chapter.title()), Chapter.slot(session.levelNumber) + 1, Chapter.SIZE),
            color = PurlColors.quiet, fontSize = 13.sp, modifier = Modifier.padding(top = 12.dp),
        )
        Text("${session.board.path.size} / ${session.puzzle.cellCount}", color = PurlColors.quiet, fontSize = 14.sp)
        Spacer(Modifier.height(8.dp))
        Board(
            puzzle = session.puzzle,
            path = session.board.path.toList(),
            reveal = session.reveal,
            design = if (session.reveal > 0f) session.design else null,
            hintCells = session.hintCells,
            flashCell = session.flashCell,
            mood = session.mood,
            yarn = progress.yarn,
            buttonHex = buttons?.mainHex,
            buttonAccent = buttons?.accentHex,
            buttonInkLight = buttons?.isLight ?: true,
            enabled = !session.locked,
            onTouch = { cell, first -> session.touch(cell, first) },
            onRelease = { session.release() },
        )
        if (session.showTangleTip) {
            Text(context.t("Purl got tangled"), fontWeight = FontWeight.Bold, modifier = Modifier.padding(top = 8.dp))
            Text(context.t("No holes were left to go. The yarn winds back to the last button and Düğüm takes a spool. Keep all 3 for a gold stitch."), color = PurlColors.quiet, fontSize = 13.sp)
        }
        if (session.kittenVisible) Text(context.t("Düğüm, napping"), modifier = Modifier.padding(top = 6.dp))
        Spacer(Modifier.weight(1f))
        if (session.showCompact || session.showPatch) {
            PatchCard(session, billing.noAds, onNext = {
                if (session.levelNumber >= 8 && session.flawless && ReviewMoments.shouldAskAfterLevel(session.levelNumber, true)) {
                    // Play in-app review is requested from the activity when a review moment lands.
                }
                session.next()
            }, onHome = onHome, onShare = {
                progress.award(Badges.showOff)
                val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, "Purl\n${AppLinks.playStore}")
                context.startActivity(Intent.createChooser(send, context.t("Share")))
            }, onNoAds = {
                NoAdsOffer.markOffered()
                onNoAds()
            })
        } else {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                RoundIconButton(context.t("Undo"), enabled = !session.locked && (session.board.path.size > 1)) { session.undo() }
                RoundIconButton(context.t("Needle"), badge = if (progress.data.needles > 0) "${progress.data.needles}" else "+", enabled = !session.locked) { session.hint() }
                RoundIconButton(context.t("Restart"), enabled = !session.locked && session.board.path.size > 1) { session.restart() }
            }
        }
        if (session.showNeedleBox) NeedleBox(progress, ads, billing, onClose = { session.showNeedleBox = false })
        if (session.showMemory) MemoryScreen(session.chapter) { session.showMemory = false; session.showChapter = true }
        if (session.showChapter) {
            Text(context.tf("%@ quilt", context.t(session.chapter.title())), fontFamily = FontFamily.Serif, fontSize = 28.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(top = 8.dp))
            PrimaryButton(context.t("Continue")) { session.load(session.chapter.lastLevel + 1) }
        }
    }
}

@Composable
private fun PatchCard(session: GameSession, noAds: Boolean, onNext: () -> Unit, onHome: () -> Unit, onShare: () -> Unit, onNoAds: () -> Unit) {
    val context = LocalContext.current
    Column {
        Text(if (session.flawless) context.t("Flawless: all 3 spools. A gold stitch for the quilt.") else context.t("One thread. Every hole. Buttons in order."), color = PurlColors.ink, fontWeight = FontWeight.Bold)
        Text(clock(session.finalSeconds ?: 0), color = PurlColors.quiet)
        if (!session.progress.newSewing.isEmpty) {
            Text(session.progress.newSewing.items.joinToString { context.t(it.name) }, color = PurlColors.sewn)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 8.dp)) {
            Box(Modifier.weight(1f)) { SecondaryButton(context.t("Share")) { onShare() } }
            Box(Modifier.weight(1f)) { PrimaryButton(context.t("Next")) { onNext() } }
        }
        if (!noAds && session.levelNumber >= AdPolicy.firstInterstitialLevel && NoAdsOffer.isDue) {
            Text(context.t("Remove ads"), color = PurlColors.yarnDark, fontWeight = FontWeight.Bold, modifier = Modifier.padding(top = 8.dp).clickable(onClick = onNoAds))
        }
        Text(context.t("Home"), modifier = Modifier.padding(top = 6.dp).clickable(onClick = onHome), color = PurlColors.quiet)
    }
}

@Composable
private fun NeedleBox(progress: ProgressStore, ads: AdsController, billing: BillingStore, onClose: () -> Unit) {
    val context = LocalContext.current
    val activity = context as Activity
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(PurlColors.card).padding(16.dp)) {
        Text(context.t("The needle box is empty"), fontFamily = FontFamily.Serif, fontSize = 24.sp, fontWeight = FontWeight.Bold)
        Text(context.t("A needle stitches the next three holes for you. Purl can open a fresh box."), color = PurlColors.quiet)
        val free = progress.freeBoxesLeft()
        if (billing.noAds && free > 0) {
            PrimaryButton(context.t("2 needles · free")) {
                if (progress.openFreeBox()) Track.freeNeedleBox(free - 1)
                onClose()
            }
        } else {
            PrimaryButton(context.t("2 needles · watch an ad"), enabled = ads.rewardedReady || !ads.configured) {
                if (!ads.configured) {
                    Track.rewardedAd("needles", "free")
                    progress.addNeedles(2)
                    onClose()
                } else {
                    ads.showRewarded(activity) { result ->
                        Track.rewardedAd("needles", result.name)
                        if (result == AdsController.RewardedResult.earned) {
                            progress.addNeedles(2)
                            onClose()
                        }
                    }
                }
            }
        }
        NeedlePacks(billing)
        SecondaryButton(context.t("Not now"), onClick = onClose)
    }
}

@Composable
private fun NeedlePacks(billing: BillingStore) {
    val context = LocalContext.current
    val activity = context as Activity
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 8.dp)) {
        NeedlePack.entries.forEach { pack ->
            val price = billing.needlePrices[pack.productId] ?: "${pack.needles}"
            Box(Modifier.weight(1f)) {
                SecondaryButton("$price") {
                    billing.buy(activity, pack)
                }
            }
        }
    }
}

@Composable
private fun ThreadsScreen(progress: ProgressStore, initial: String, onBack: () -> Unit) {
    val context = LocalContext.current
    var tab by remember { mutableStateOf(initial) }
    val tabs = listOf("threads", "needles", "buttons", "thimbles", "kitten", "pins")
    LaunchedEffect(Unit) {
        progress.markSewingSeen()
        if (tab == "pins") progress.markBadgesSeen()
        Track.collectionOpened(tab, if (tab == "pins") progress.data.badges.size else SewingBox.all.count { progress.owns(it) })
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
        Text(context.t("Back"), modifier = Modifier.clickable(onClick = onBack), fontWeight = FontWeight.Bold)
        Text(context.t("Sewing box"), fontFamily = FontFamily.Serif, fontSize = 26.sp, fontWeight = FontWeight.Bold)
        Row(Modifier.horizontalScrollSafe(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            tabs.forEach { name ->
                val label = when (name) {
                    "threads" -> context.t("Threads")
                    "needles" -> context.t("Needles")
                    "buttons" -> context.t("Buttons")
                    "thimbles" -> context.t("Thimbles")
                    "kitten" -> "Düğüm"
                    else -> context.t("Pins")
                }
                Text(label, color = if (tab == name) Color.White else PurlColors.ink, modifier = Modifier.clip(RoundedCornerShape(20.dp)).background(if (tab == name) PurlColors.sewn else PurlColors.card).clickable { tab = name }.padding(horizontal = 12.dp, vertical = 8.dp), fontWeight = FontWeight.Bold)
            }
        }
        Spacer(Modifier.height(12.dp))
        when (tab) {
            "threads" -> Yarn.all.forEach { yarn -> YarnRow(progress, yarn) }
            "pins" -> Badges.all.forEach { badge ->
                val owned = progress.hasBadge(badge.id)
                Text((if (owned || !badge.isSecret) context.t(badge.title) else context.t(badge.hint ?: badge.detail)), fontWeight = FontWeight.Bold, modifier = Modifier.padding(vertical = 6.dp))
                if (owned) Text(context.t(badge.detail), color = PurlColors.quiet, fontSize = 13.sp)
            }
            else -> {
                val slot = when (tab) {
                    "needles" -> SewingSlot.needle
                    "buttons" -> SewingSlot.buttons
                    "thimbles" -> SewingSlot.thimble
                    else -> SewingSlot.kitten
                }
                SewingBox.shown(slot).forEach { item -> ItemRow(progress, item) }
            }
        }
        if (tab == "pins") {
            Text(context.t("Google Play Games leaderboards are not connected yet."), color = PurlColors.quiet, modifier = Modifier.padding(top = 16.dp))
        }
    }
}

@Composable
private fun YarnRow(progress: ProgressStore, yarn: Yarn) {
    val context = LocalContext.current
    val owned = yarn.isOwned(progress.data.level)
    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp).clickable(enabled = owned) { progress.chooseYarn(yarn) }, verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(28.dp).clip(RoundedCornerShape(14.dp)).background(hex(yarn.mainHex)))
        Text(context.t(yarn.name), modifier = Modifier.padding(start = 10.dp), fontWeight = FontWeight.Bold, color = if (owned) PurlColors.ink else PurlColors.quiet)
        if (progress.yarn.id == yarn.id) Text("  ✓", color = PurlColors.sewn)
    }
}

@Composable
private fun ItemRow(progress: ProgressStore, item: SewingItem) {
    val context = LocalContext.current
    val owned = progress.owns(item)
    val worn = progress.equipped(item.slot)?.id == item.id
    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp).clickable(enabled = owned && item.slot.wearable) {
        progress.equip(if (worn && item.slot == SewingSlot.kitten) null else item, item.slot)
        Track.collectionOpened("equip", 0)
    }, verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(28.dp).clip(RoundedCornerShape(8.dp)).background(hex(item.mainHex)))
        Column(Modifier.padding(start = 10.dp)) {
            Text(context.t(item.name), fontWeight = FontWeight.Bold, color = if (owned) PurlColors.ink else PurlColors.quiet)
            Text(if (worn) context.t("Worn") else if (owned) context.t("Tap to wear") else context.t("Locked"), color = PurlColors.quiet, fontSize = 12.sp)
        }
    }
}

@Composable
private fun AlbumScreen(progress: ProgressStore, packs: PackStore, onBack: () -> Unit, onDay: (String) -> Unit) {
    val context = LocalContext.current
    val months = MonthQuilt.months(progress.data.daily)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp)) {
        Text(context.t("Back"), modifier = Modifier.clickable(onClick = onBack), fontWeight = FontWeight.Bold)
        Text(context.t("Album"), fontFamily = FontFamily.Serif, fontSize = 26.sp, fontWeight = FontWeight.Bold)
        months.forEach { month ->
            Text(PurlTime.monthTitle(month.year, month.month), fontWeight = FontWeight.Bold, modifier = Modifier.padding(top = 16.dp))
            Text(context.tf("%lld daily patches", month.stitched(progress.data.daily)), color = PurlColors.quiet, fontSize = 13.sp)
            val today = PurlTime.dayKey(Instant.now())
            for (day in 1..month.dayCount()) {
                val key = month.key(day)
                val done = progress.result(key) != null
                if (done || key < today) {
                    Text(key + if (done) "  ✓" else "", modifier = Modifier.clickable { onDay(key) }.padding(vertical = 2.dp), color = if (done) PurlColors.sewn else PurlColors.quiet)
                }
            }
        }
    }
}

@Composable
private fun NoAdsScreen(billing: BillingStore, source: String, onBack: () -> Unit) {
    val context = LocalContext.current
    val activity = context as Activity
    LaunchedEffect(Unit) { Track.noAds("opened", source) }
    Column(Modifier.fillMaxSize().padding(20.dp)) {
        Text(context.t("Close"), modifier = Modifier.align(Alignment.End).clickable(onClick = onBack), fontWeight = FontWeight.Bold)
        Text(context.t("Stitch without interruptions"), fontFamily = FontFamily.Serif, fontSize = 30.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Text(context.t("No ads between levels, ever."), modifier = Modifier.padding(top = 16.dp))
        Text(context.t("Needle boxes open without an ad, three a day."))
        Text(stringResource(R.string.no_ads_stays_with_account))
        Spacer(Modifier.weight(1f))
        if (billing.noAds) Text(context.t("Ads are off. Thank you for supporting Purl."), color = PurlColors.sewn, fontWeight = FontWeight.Bold)
        else PrimaryButton(billing.removeAdsTitle) { billing.buyNoAds(activity); Track.noAds("opened", "buy") }
        Text(context.t("Restore purchase"), modifier = Modifier.align(Alignment.CenterHorizontally).padding(top = 12.dp).clickable { billing.restore() }, color = PurlColors.quiet)
        billing.message?.let { Text(it, color = PurlColors.quiet, modifier = Modifier.padding(top = 8.dp)) }
        Text(stringResource(R.string.no_ads_payment_charged), color = PurlColors.quiet, fontSize = 12.sp, modifier = Modifier.padding(top = 8.dp))
    }
}

@Composable
private fun NeedleShopScreen(billing: BillingStore, onBack: () -> Unit) {
    val context = LocalContext.current
    Column(Modifier.fillMaxSize().padding(20.dp)) {
        Text(context.t("Back"), modifier = Modifier.clickable(onClick = onBack))
        Text(context.t("Buy needles"), fontFamily = FontFamily.Serif, fontSize = 28.sp, fontWeight = FontWeight.Bold)
        NeedlePacks(billing)
        billing.message?.let { Text(it, color = PurlColors.quiet) }
    }
}

@Composable
private fun SettingsScreen(
    progress: ProgressStore,
    billing: BillingStore,
    ads: AdsController,
    onBack: () -> Unit,
    onStory: () -> Unit,
    onNoAds: () -> Unit,
    onHow: () -> Unit,
    onNeedles: () -> Unit,
    onThreads: () -> Unit,
) {
    val context = LocalContext.current
    var sound by remember { mutableStateOf(SoundPlayer.enabled) }
    var haptics by remember { mutableStateOf(HapticPlayer.enabled) }
    var reminders by remember { mutableStateOf(Reminders.isOn) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp)) {
        Text(context.t("Done"), modifier = Modifier.align(Alignment.End).clickable(onClick = onBack), fontWeight = FontWeight.Bold)
        Text(context.t("Settings"), fontFamily = FontFamily.Serif, fontSize = 28.sp, fontWeight = FontWeight.Bold)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(context.t("Sound"), Modifier.weight(1f)); Switch(sound, onCheckedChange = { sound = it; SoundPlayer.enabled = it })
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(context.t("Haptics"), Modifier.weight(1f)); Switch(haptics, onCheckedChange = { haptics = it; HapticPlayer.enabled = it })
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(context.t("Daily patch reminder"), Modifier.weight(1f))
            Switch(reminders, onCheckedChange = {
                reminders = it
                if (it) Reminders.enable() else Reminders.disable()
            })
        }
        Text(context.t("Purl reminds you around the time you usually play, and goes quiet after a week away."), color = PurlColors.quiet, fontSize = 13.sp)
        Text(context.t("How to play"), modifier = Modifier.padding(top = 16.dp).clickable(onClick = onHow), fontWeight = FontWeight.Bold)
        Text(context.t("Watch the story again"), modifier = Modifier.padding(top = 10.dp).clickable(onClick = onStory))
        Text(context.t("Needles") + ": ${progress.data.needles}", modifier = Modifier.padding(top = 10.dp))
        Text(context.t("Patches stitched") + ": ${progress.data.levelsSolved}")
        Text(if (billing.noAds) context.t("Ads are off") else billing.removeAdsTitle, modifier = Modifier.padding(top = 16.dp).clickable(onClick = onNoAds), fontWeight = FontWeight.Bold, color = PurlColors.yarnDark)
        Text(context.t("Buy needles"), modifier = Modifier.padding(top = 8.dp).clickable(onClick = onNeedles))
        Text(context.t("Restore purchase"), modifier = Modifier.padding(top = 8.dp).clickable { billing.restore() })
        Text(context.t("Privacy choices"), modifier = Modifier.padding(top = 8.dp).clickable { ads.openPrivacyChoices(context as Activity) })
        Text(context.t("Sewing box"), modifier = Modifier.padding(top = 8.dp).clickable(onClick = onThreads))
        Text(context.t("Today's leaderboard") + " · " + context.t("Google Play Games is not connected on Android yet."), color = PurlColors.quiet, modifier = Modifier.padding(top = 16.dp), fontSize = 13.sp)
        Text(AppLinks.privacy, color = PurlColors.sewn, modifier = Modifier.padding(top = 12.dp))
        Text("Purl 1.3.0", color = PurlColors.quiet, modifier = Modifier.padding(top = 12.dp))
    }
}

@Composable
private fun HowToScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    Column(Modifier.fillMaxSize().padding(24.dp)) {
        Text(context.t("How to play"), fontFamily = FontFamily.Serif, fontSize = 28.sp, fontWeight = FontWeight.Bold)
        Text(context.t("Start on button 1 and drag. Purl is the yarn."), modifier = Modifier.padding(top = 16.dp))
        Text(context.t("Sew the buttons in order: 1, 2, 3…"))
        Text(context.t("Pass through every hole once and finish on the last button."))
        Text(context.t("Dashed seams can't be crossed. Drag back over the yarn to undo."))
        Text(context.t("If Purl runs out of holes, the yarn tangles and a spool is lost. Finish with all 3 for a gold stitch."))
        Text(context.t("Each finished level becomes a patch in Nine's quilt."))
        Spacer(Modifier.weight(1f))
        PrimaryButton(context.t("Close"), onClick = onBack)
    }
}

@Composable
private fun PrologueScreen(onDone: () -> Unit) {
    val context = LocalContext.current
    var scene by remember { mutableIntStateOf(0) }
    val colors = listOf(hex(0x2A3557), hex(0x2A3557), PurlColors.linenDeep, PurlColors.linenDeep)
    Column(
        Modifier.fillMaxSize().background(colors[scene]).clickable {
            if (scene < Prologue.captions.lastIndex) scene++ else onDone()
        }.padding(28.dp),
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Text("Purl", color = if (scene < 2) PurlColors.thread else PurlColors.yarnDark, fontFamily = FontFamily.Serif, fontSize = 28.sp)
        Box(Modifier.fillMaxWidth().height(220.dp).clip(RoundedCornerShape(28.dp)).background(if (scene < 2) hex(0x1E2A44) else PurlColors.card), contentAlignment = Alignment.Center) {
            Text(if (scene == 0) "Quilt" else if (scene == 1) "Düğüm" else if (scene == 2) "Purl" else "Nine", color = PurlColors.yarn, fontFamily = FontFamily.Serif, fontSize = 40.sp)
        }
        Text(context.t(Prologue.captions[scene]), color = if (scene < 2) PurlColors.thread else PurlColors.ink, fontSize = 18.sp)
        Text(if (scene == Prologue.captions.lastIndex) context.t("Start stitching") else context.t("Next"), color = PurlColors.yarn, fontWeight = FontWeight.Bold)
    }
}

@Composable
private fun MemoryScreen(chapter: Chapter, onDone: () -> Unit) {
    val context = LocalContext.current
    var frame by remember { mutableIntStateOf(0) }
    val captions = Memories.captions[chapter.number].orEmpty()
    val caption = captions.getOrElse(frame) { "" }
    Column(Modifier.fillMaxSize().background(PurlColors.paper).padding(24.dp).clickable {
        Track.memoryViewed(chapter.number, frame < captions.lastIndex)
        if (frame < captions.lastIndex) frame++ else onDone()
    }) {
        Text(context.t(chapter.title()), fontFamily = FontFamily.Serif, fontSize = 26.sp, fontWeight = FontWeight.Bold)
        Box(Modifier.padding(top = 24.dp).fillMaxWidth().height(280.dp).clip(RoundedCornerShape(12.dp)).background(hex(chapter.palette[frame % chapter.palette.size])))
        Text(context.t(caption), modifier = Modifier.padding(top = 16.dp), fontSize = 18.sp)
        Text("${frame + 1} / ${Memories.framesPerChapter}", color = PurlColors.quiet, modifier = Modifier.padding(top = 8.dp))
    }
}

private fun clock(seconds: Int) = "%d:%02d".format(seconds / 60, seconds % 60)

private fun Modifier.horizontalScrollSafe(): Modifier = this
