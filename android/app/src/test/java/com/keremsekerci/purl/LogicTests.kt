package com.keremsekerci.purl

import com.keremsekerci.purl.core.DailyResult
import com.keremsekerci.purl.core.Edge
import com.keremsekerci.purl.core.L10nIndex
import com.keremsekerci.purl.core.PackStore
import com.keremsekerci.purl.core.PathBoard
import com.keremsekerci.purl.core.ProgressData
import com.keremsekerci.purl.core.ProgressStore
import com.keremsekerci.purl.core.PurlTime
import com.keremsekerci.purl.core.Puzzle
import com.keremsekerci.purl.core.SavedRun
import com.keremsekerci.purl.core.kicker
import com.keremsekerci.purl.services.AdPolicy
import com.keremsekerci.purl.services.Analytics
import com.keremsekerci.purl.services.AppLinks
import com.keremsekerci.purl.services.BoardMood
import com.keremsekerci.purl.services.DeepLink
import com.keremsekerci.purl.services.MemoryStore
import com.keremsekerci.purl.services.NeedlePack
import com.keremsekerci.purl.services.PlayGames
import com.keremsekerci.purl.services.Products
import com.keremsekerci.purl.services.Pt
import com.keremsekerci.purl.services.PurlMood
import com.keremsekerci.purl.services.Reminders
import com.keremsekerci.purl.services.ReviewMoments
import com.keremsekerci.purl.services.Track
import com.keremsekerci.purl.services.TutorialHand
import com.keremsekerci.purl.story.Badges
import com.keremsekerci.purl.story.Chapter
import com.keremsekerci.purl.story.Memories
import com.keremsekerci.purl.story.MonthQuilt
import com.keremsekerci.purl.story.PatchDesign
import com.keremsekerci.purl.story.Prologue
import com.keremsekerci.purl.story.SewingBox
import com.keremsekerci.purl.story.SewingRule
import com.keremsekerci.purl.story.SewingSlot
import com.keremsekerci.purl.story.Yarn
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.temporal.ChronoUnit
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.w3c.dom.Element
import javax.xml.parsers.DocumentBuilderFactory

class PathBoardTests {
    private fun small(walls: List<Edge> = emptyList()) = Puzzle(
        "t", com.keremsekerci.purl.core.Tier.intro, 2, 3, mapOf(0 to 1, 3 to 2), walls.toSet(),
        listOf(0, 1, 2, 5, 4, 3), 0,
    )

    @Test fun startsOnOne() {
        val board = PathBoard(small())
        assertEquals(listOf(0), board.path)
        assertEquals(1, board.reachedNumber)
        assertFalse(board.isSolved)
    }

    @Test fun solvesAlongSolution() {
        val board = PathBoard(small())
        assertTrue(board.move(1) is PathBoard.Step.Extended)
        assertTrue(board.move(2) is PathBoard.Step.Extended)
        assertTrue(board.move(5) is PathBoard.Step.Extended)
        assertTrue(board.move(4) is PathBoard.Step.Extended)
        assertTrue(board.move(3) is PathBoard.Step.Solved)
        assertTrue(board.isSolved)
    }

    @Test fun cannotFinishEarly() {
        val board = PathBoard(small())
        assertTrue(board.move(3) is PathBoard.Step.Blocked)
        assertEquals(listOf(0), board.path)
    }

    @Test fun nonAdjacentIsIgnored() {
        val board = PathBoard(small())
        assertTrue(board.move(2) is PathBoard.Step.Ignored)
        assertTrue(board.move(4) is PathBoard.Step.Ignored)
    }

    @Test fun wallBlocksStep() {
        val board = PathBoard(small(listOf(Edge.between(0, 1))))
        assertTrue(board.move(1) is PathBoard.Step.Ignored)
    }

    @Test fun numbersMustComeInOrder() {
        val puzzle = Puzzle("o", com.keremsekerci.purl.core.Tier.intro, 1, 4, mapOf(0 to 1, 1 to 3, 2 to 2, 3 to 4), emptySet(), listOf(0, 1, 2, 3), 0)
        val board = PathBoard(puzzle)
        assertTrue(board.move(1) is PathBoard.Step.Blocked)
    }

    @Test fun reachedNumberSignal() {
        val puzzle = Puzzle("r", com.keremsekerci.purl.core.Tier.intro, 1, 3, mapOf(0 to 1, 1 to 2, 2 to 3), emptySet(), listOf(0, 1, 2), 0)
        val board = PathBoard(puzzle)
        val step = board.move(1)
        assertTrue(step is PathBoard.Step.ReachedNumber && step.number == 2)
        assertEquals(2, board.reachedNumber)
        assertTrue(board.move(2) is PathBoard.Step.Solved)
    }

    @Test fun movingBackCutsTheLine() {
        val board = PathBoard(small())
        board.move(1); board.move(2); board.move(5)
        assertTrue(board.move(1) is PathBoard.Step.Retracted)
        assertEquals(listOf(0, 1), board.path)
        assertFalse(board.contains(2))
        assertFalse(board.contains(5))
    }

    @Test fun undoAndReset() {
        val board = PathBoard(small())
        board.move(1); board.move(2); board.undo()
        assertEquals(listOf(0, 1), board.path)
        board.reset()
        assertEquals(listOf(0), board.path)
        board.undo()
        assertEquals(listOf(0), board.path)
    }

    @Test fun hintCutsWrongPartAndExtends() {
        val board = PathBoard(small())
        board.move(1); board.move(4)
        assertEquals(2, board.correctPrefix)
        assertEquals(listOf(2, 5), board.applyHint(2))
        assertEquals(listOf(0, 1, 2, 5), board.path)
    }

    @Test fun hintCanFinish() {
        val board = PathBoard(small())
        board.applyHint(99)
        assertTrue(board.isSolved)
    }

    @Test fun deadEndIsATangle() {
        val board = PathBoard(small())
        assertTrue(board.move(1) is PathBoard.Step.Extended)
        assertTrue(board.move(4) is PathBoard.Step.Extended)
        assertFalse(board.isTangled)
        board.move(5); board.move(2)
        assertTrue(board.isTangled)
    }

    @Test fun rewindGoesBackToLastButton() {
        val board = PathBoard(small())
        board.move(1); board.move(4); board.move(5); board.move(2)
        assertEquals(4, board.rewindToLastButton())
        assertEquals(listOf(0), board.path)
        assertFalse(board.isTangled)
    }

    @Test fun solutionNeverTangles() {
        val puzzle = small()
        val board = PathBoard(puzzle)
        for (cell in puzzle.solution.drop(1)) {
            assertFalse(board.isTangled)
            board.move(cell)
        }
        assertTrue(board.isSolved)
        assertFalse(board.isTangled)
    }

    @Test fun restoreKeepsOnlyALegalLine() {
        val board = PathBoard(small())
        board.restore(listOf(0, 1, 2, 5))
        assertEquals(listOf(0, 1, 2, 5), board.path)
        board.restore(listOf(0, 2, 5))
        assertEquals(listOf(0), board.path)
        board.restore(listOf(3, 4))
        assertEquals(listOf(0), board.path)
    }

    @Test fun demoTangleOnRealLevels() {
        val store = packs()
        var found = 0
        for (n in 1..80) {
            val puzzle = store.level(n) ?: continue
            val board = PathBoard.demoTangle(puzzle) ?: continue
            assertTrue(board.isTangled)
            assertFalse(board.isSolved)
            found++
        }
        assertTrue(found > 40)
        assertNotNull(store.level(64)?.let { PathBoard.demoTangle(it) })
        assertNotNull(store.level(37)?.let { PathBoard.demoTangle(it) })
    }
}

class PackTests {
    private val store = packs()

    @Test fun packsLoad() {
        assertEquals(1000, store.levels.size)
        assertTrue(store.dailies.size > 700)
    }

    @Test fun everyLevelSolutionPlaysThrough() {
        store.levels.forEach { assertPlayable(it) }
    }

    @Test fun everyDailySolutionPlaysThrough() {
        for (key in store.dailyKeys) assertPlayable(store.dailies[key]!!)
    }

    @Test fun dailyDatesAreContiguous() {
        var previous: LocalDate? = null
        for (key in store.dailyKeys) {
            val date = LocalDate.parse(key)
            if (previous != null) assertEquals(1, ChronoUnit.DAYS.between(previous, date))
            previous = date
        }
    }

    @Test fun ladderRampsWithinEachTier() {
        val last = HashMap<com.keremsekerci.purl.core.Tier, Int>()
        for (puzzle in store.levels.drop(12)) {
            assertTrue(puzzle.effort >= (last[puzzle.tier] ?: 0))
            last[puzzle.tier] = puzzle.effort
        }
    }

    @Test fun levelsBeyondLadderStillResolve() {
        assertNotNull(store.level(1))
        assertNotNull(store.level(1000))
        assertNotNull(store.level(5000))
        assertEquals(store.level(201)?.id, store.level(1001)?.id)
    }

    @Test fun dailyFallbackPastRange() {
        val far = LocalDate.of(2031, 3, 9).atStartOfDay(ZoneOffset.UTC).toInstant()
        assertNotNull(store.daily(far))
    }

    private fun assertPlayable(puzzle: Puzzle) {
        assertEquals(puzzle.id, puzzle.cellCount, puzzle.solution.size)
        assertEquals(puzzle.startCell, puzzle.solution.first())
        assertEquals(puzzle.endCell, puzzle.solution.last())
        val numbers = puzzle.numbers.values.sorted()
        assertEquals((1..numbers.size).toList(), numbers)
        val board = PathBoard(puzzle)
        for (cell in puzzle.solution.drop(1)) {
            val step = board.move(cell)
            assertFalse("$puzzle.id step $cell $step", step is PathBoard.Step.Ignored || step is PathBoard.Step.Blocked)
        }
        assertTrue(board.isSolved)
    }
}

class ProgressStoreTests {
    @Test fun streakCountsBackFromToday() {
        val zone = ZoneOffset.UTC
        val today = Instant.now().atZone(zone).toLocalDate().atStartOfDay(zone).toInstant()
        val data = ProgressData()
        val daily = data.daily.toMutableMap()
        for (offset in 0..3) {
            val day = today.atZone(zone).minusDays(offset.toLong()).toInstant()
            daily[PurlTime.dayKey(day)] = DailyResult(60, 0)
        }
        data.daily = daily
        val store = ProgressStore(file = null, seed = data)
        assertEquals(4, store.streak(today, zone))
    }

    @Test fun streakSurvivesUntilTodayIsPlayed() {
        val zone = ZoneOffset.UTC
        val today = Instant.now().atZone(zone).toLocalDate().atStartOfDay(zone).toInstant()
        val data = ProgressData()
        val daily = data.daily.toMutableMap()
        for (offset in 1..2) {
            val day = today.atZone(zone).minusDays(offset.toLong()).toInstant()
            daily[PurlTime.dayKey(day)] = DailyResult(60, 0)
        }
        data.daily = daily
        assertEquals(2, ProgressStore(null, data).streak(today, zone))
    }

    @Test fun levelProgressOnlyMovesForward() {
        val store = ProgressStore(null, ProgressData())
        store.recordLevel(1, 0)
        store.recordLevel(2, 1)
        store.recordLevel(1, 0)
        assertEquals(3, store.data.level)
        assertEquals(3, store.data.levelsSolved)
        assertEquals(1, store.data.hintsUsed)
    }

    @Test fun firstDailyResultIsKept() {
        val store = ProgressStore(null, ProgressData())
        store.recordDaily("2026-12-07", 80, 0)
        store.recordDaily("2026-12-07", 40, 0)
        assertEquals(80, store.result("2026-12-07")?.seconds)
    }
}

class StoryTests {
    @Test fun levelsMapToChapters() {
        assertEquals(1, Chapter.fromLevel(1).number)
        assertEquals(1, Chapter.fromLevel(24).number)
        assertEquals(2, Chapter.fromLevel(25).number)
        assertEquals(3, Chapter.fromLevel(64).number)
        assertEquals(15, Chapter.slot(64))
        assertTrue(Chapter.isLastPatch(24))
        assertFalse(Chapter.isLastPatch(25))
        assertEquals(49..72, Chapter(3).levels)
    }

    @Test fun titles() {
        assertEquals("Nine's kitchen", Chapter(1).title())
        assertEquals("Coming home", Chapter(10).title())
        assertEquals("Winter quilt 1", Chapter(11).title())
        assertEquals("Winter quilt 2", Chapter(15).title())
        assertEquals(6, Chapter(1).palette.size)
    }

    @Test fun stableHash() {
        assertEquals(2_725_752_107_901_890_649L, PatchDesign.stableHash("L-1").toLong())
    }

    @Test fun runsFollowTheButtons() {
        val store = packs()
        for (n in 1..200) {
            val puzzle = store.level(n)!!
            val design = PatchDesign.of(puzzle, Chapter.fromLevel(n).palette)
            assertEquals(puzzle.lastNumber - 1, design.runCount)
            var previous = 0
            for (cell in puzzle.solution) {
                val run = design.run[cell]
                assertTrue(run == previous || run == previous + 1)
                previous = run
            }
            for (i in 1 until design.runCount) {
                assertTrue(design.colorSlots[i] != design.colorSlots[i - 1])
                assertTrue(design.motifs[i] != design.motifs[i - 1])
            }
        }
    }

    @Test fun samePuzzleSamePatch() {
        val puzzle = packs().level(64)!!
        val a = PatchDesign.of(puzzle, Chapter.fromLevel(64).palette)
        val b = PatchDesign.of(puzzle, Chapter.fromLevel(64).palette)
        assertTrue(a.colorSlots.contentEquals(b.colorSlots))
        assertEquals(a.motifs, b.motifs)
        assertTrue(a.run.contentEquals(b.run))
    }

    @Test fun melodyHasOneNotePerButtonAndResolves() {
        val store = packs()
        for (n in 1..200) {
            val puzzle = store.level(n)!!
            val notes = PatchDesign.melody(puzzle)
            assertEquals(puzzle.lastNumber, notes.size)
            assertEquals(72, notes.last())
            assertTrue(notes.all { it in PatchDesign.scale })
        }
        assertTrue(PatchDesign.melody(store.level(1)!!).contentEquals(intArrayOf(69, 74, 72, 69, 67, 64, 67, 72)))
    }

    @Test fun yarns() {
        assertEquals(11, Yarn.all.size)
        assertEquals(Yarn.all.size, Yarn.all.map { it.id }.toSet().size)
        for (n in 1..10) assertNotNull(Yarn.earned(n))
        assertNull(Yarn.earned(0))
        assertNull(Yarn.earned(11))
        val sage = Yarn.find("sage")
        assertTrue(Yarn.terracotta.isOwned(1))
        assertFalse(sage.isOwned(24))
        assertTrue(sage.isOwned(25))
        assertEquals(Yarn.terracotta, Yarn.find("nope"))
    }

    @Test fun choosingNeedsOwnership() {
        val seed = ProgressData(level = 10)
        val store = ProgressStore(null, seed)
        store.chooseYarn(Yarn.find("sage"))
        assertEquals(Yarn.terracotta, store.yarn)
        store.recordLevel(24, 0)
        store.chooseYarn(Yarn.find("sage"))
        assertEquals("sage", store.yarn.id)
    }
}

class ProgressUpgradeTests {
    @Test fun oldFilesStillLoad() {
        val data = ProgressStore.decode("""{"level":5,"levelsSolved":4,"hintsUsed":1,"daily":{"2026-12-01":{"seconds":80,"hints":0}}}""")
        assertEquals(5, data.level)
        assertEquals(4, data.levelsSolved)
        assertEquals(80, data.daily["2026-12-01"]?.seconds)
        assertEquals(ProgressData.startingNeedles, data.needles)
        assertFalse(data.seenPrologue)
        assertNull(data.run)
    }

    @Test fun roundTrip() {
        val data = ProgressData(level = 9, needles = 1, seenPrologue = true, run = SavedRun(9, listOf(0, 1, 2), 2))
        val decoded = ProgressStore.decode(ProgressStore.json.encodeToString(ProgressData.serializer(), data))
        assertEquals(data, decoded)
    }

    @Test fun needles() {
        val store = ProgressStore(null, ProgressData())
        assertTrue(store.useNeedle())
        assertTrue(store.useNeedle())
        assertTrue(store.useNeedle())
        assertFalse(store.useNeedle())
        store.addNeedles(2)
        assertEquals(2, store.data.needles)
    }

    @Test fun finishingAChapterFillsTheNeedleBox() {
        val store = ProgressStore(null, ProgressData(level = 24))
        assertTrue(store.recordLevel(24, 0))
        assertEquals(ProgressData.startingNeedles + ProgressData.needlesPerChapter, store.data.needles)
        assertFalse(store.recordLevel(24, 0))
    }

    @Test fun flawlessLevelsKeepTheirGoldStitch() {
        val store = ProgressStore(null, ProgressData())
        store.recordLevel(1, 0, flawless = true)
        store.recordLevel(2, 1)
        assertTrue(store.isFlawless(1))
        assertFalse(store.isFlawless(2))
        store.recordLevel(1, 2, flawless = false)
        assertTrue(store.isFlawless(1))
    }

    @Test fun freeNeedleBoxesStopAtThreeADay() {
        val store = ProgressStore(null, ProgressData(needles = 0))
        assertEquals(ProgressData.freeBoxesPerDay, store.freeBoxesLeft("2026-12-10"))
        repeat(ProgressData.freeBoxesPerDay) { assertTrue(store.openFreeBox("2026-12-10")) }
        assertFalse(store.openFreeBox("2026-12-10"))
        assertEquals(0, store.freeBoxesLeft("2026-12-10"))
        assertEquals(ProgressData.freeBoxesPerDay * ProgressData.needlesPerBox, store.data.needles)
        assertEquals(ProgressData.freeBoxesPerDay, store.freeBoxesLeft("2026-12-11"))
        assertTrue(store.openFreeBox("2026-12-11"))
        assertEquals(ProgressData.freeBoxesPerDay - 1, store.freeBoxesLeft("2026-12-11"))
    }

    @Test fun lateDailiesFillTheQuiltButNotTheStreak() {
        val zone = PurlTime.UTC
        val today = LocalDate.of(2026, 12, 20).atTime(12, 0).atZone(zone).toInstant()
        fun key(back: Int) = PurlTime.dayKey(today.atZone(zone).minusDays(back.toLong()).toInstant(), zone)
        val store = ProgressStore(null, ProgressData())
        store.recordDaily(key(1), 60, 0)
        store.recordDaily(key(2), 60, 0, late = true)
        store.recordDaily(key(3), 60, 0)
        assertEquals(1, store.streak(today, zone))
        assertTrue(store.result(key(2))?.isLate == true)
        assertFalse(store.result(key(1))?.isLate == true)
        val stats = SewingBox.stats(store.data, zone)
        assertEquals(3, stats.dailyCount)
        assertEquals(1, stats.bestStreak)
    }

    @Test fun needlePacksArriveOnce() {
        val store = ProgressStore(null, ProgressData(needles = 0))
        assertTrue(store.addPurchasedNeedles(NeedlePack.medium.needles, "2000000123"))
        assertFalse(store.addPurchasedNeedles(NeedlePack.medium.needles, "2000000123"))
        assertEquals(30, store.data.needles)
        assertEquals(listOf(10, 30, 80), NeedlePack.entries.map { it.needles })
    }

    @Test fun savedRunClearsWhenTheLevelIsSolved() {
        val store = ProgressStore(null, ProgressData())
        store.saveRun(1, listOf(0, 1), 3)
        assertEquals(listOf(0, 1), store.savedRun(1)?.path)
        assertNull(store.savedRun(2))
        store.recordLevel(1, 0)
        assertNull(store.savedRun(1))
    }
}

class SewingBoxTests {
    private fun days(y: Int, m: Int, range: IntRange): Map<String, DailyResult> =
        range.associate { "%04d-%02d-%02d".format(y, m, it) to DailyResult(60, 0) }

    @Test fun catalogue() {
        assertEquals(28, SewingBox.all.size)
        assertEquals(28, SewingBox.all.map { it.id }.toSet().size)
        assertEquals(7, SewingBox.items(SewingSlot.needle).size)
        assertEquals(11, SewingBox.items(SewingSlot.buttons).size)
        assertEquals(5, SewingBox.items(SewingSlot.thimble).size)
        assertEquals(5, SewingBox.items(SewingSlot.kitten).size)
        assertEquals(2, SewingBox.all.count { it.rule == SewingRule.Start })
        for (n in 1..10) assertTrue(SewingBox.items(SewingSlot.buttons).any { it.rule == SewingRule.ChapterDone(n) })
    }

    @Test fun freshPlayerOwnsOnlyTheStarters() {
        val store = ProgressStore(null, ProgressData())
        assertEquals(setOf("needle.steel", "buttons.mustard"), store.data.sewing)
        assertTrue(store.unseenSewing.isEmpty())
        assertEquals("needle.steel", store.equipped(SewingSlot.needle)?.id)
        assertEquals("buttons.mustard", store.equipped(SewingSlot.buttons)?.id)
        assertNull(store.equipped(SewingSlot.kitten))
        assertTrue(store.newSewing.isEmpty)
    }

    @Test fun backfillFromOldProgress() {
        val seed = ProgressData(level = 73, daily = days(2026, 12, 1..7))
        val store = ProgressStore(null, seed)
        val owned = store.data.sewing
        for (id in listOf("buttons.wood", "buttons.shell", "buttons.buoy", "needle.net", "thimble.cotton", "thimble.copper", "needle.redbead")) {
            assertTrue(id, owned.contains(id))
        }
        assertFalse(owned.contains("buttons.snow"))
        assertFalse(owned.contains("kitten.ribbon"))
        assertEquals(7, store.unseenSewing.size)
        assertTrue(store.newSewing.isEmpty)
        assertEquals(7, store.waitingInBox.items.size)
        store.markSewingSeen()
        assertTrue(store.unseenSewing.isEmpty())
        assertTrue(store.waitingInBox.isEmpty)
    }

    @Test fun setBonusIsPaidOnce() {
        val store = ProgressStore(null, ProgressData(daily = days(2027, 2, 1..28)))
        assertTrue(SewingBox.items(SewingSlot.thimble).all { store.owns(it) })
        assertEquals(ProgressData.startingNeedles + SewingBox.needlesPerSet, store.data.needles)
        store.refreshSewing()
        assertEquals(ProgressData.startingNeedles + SewingBox.needlesPerSet, store.data.needles)
        assertEquals(setOf("thimble"), store.data.sewingBonus)
    }

    @Test fun firstTangleEarnsTheRibbon() {
        val store = ProgressStore(null, ProgressData())
        store.recordTangle()
        assertEquals(listOf("kitten.ribbon"), store.newSewing.items.map { it.id })
        store.recordTangle()
        assertEquals(1, store.newSewing.items.size)
    }

    @Test fun noNeedleSolvesCountFirstTimeOnly() {
        val store = ProgressStore(null, ProgressData())
        for (level in 1..9) store.recordLevel(level, 0)
        store.recordLevel(10, 1)
        store.recordLevel(3, 0)
        assertEquals(9, store.data.noNeedleSolves)
        assertFalse(store.data.sewing.contains("needle.brass"))
        store.recordLevel(11, 0)
        assertTrue(store.data.sewing.contains("needle.brass"))
        assertEquals(listOf("needle.brass"), store.newSewing.items.map { it.id })
    }
}

class BadgeTests {
    private val utc = PurlTime.UTC
    private fun utcDate(y: Int, m: Int, d: Int, h: Int = 12, min: Int = 0): Instant =
        LocalDateTime.of(y, m, d, h, min).toInstant(ZoneOffset.UTC)

    @Test fun catalogue() {
        assertEquals(26, Badges.all.size)
        assertEquals(12, Badges.secretCount)
        assertEquals(26, Badges.all.map { it.id }.toSet().size)
        assertTrue(Badges.all.all { it.points in 1..100 })
        assertTrue(Badges.all.sumOf { it.points } <= 1000)
        assertEquals(1000, packs().levels.size)
        for (badge in Badges.all) {
            assertTrue(badge.gameCenterId.startsWith("com.keremsekerci.snakedoku.badge."))
            assertTrue(badge.gameCenterId.length <= 100)
            for (d in listOfNotNull(badge.glyph.fill, badge.glyph.stroke)) {
                assertFalse(badge.id, d.any { it == 'a' || it == 'A' })
            }
        }
    }

    @Test fun backfillIsQuiet() {
        val store = ProgressStore(null, ProgressData(level = 64, flawless = setOf(50)))
        assertTrue(store.hasBadge("first_knot"))
        assertTrue(store.hasBadge("first_quilt"))
        assertTrue(store.hasBadge("first_gold"))
        assertFalse(store.hasBadge("three_quilts"))
        assertTrue(store.newBadges.isEmpty())
        assertEquals(setOf("first_knot", "first_quilt", "first_gold"), store.unseenBadges.map { it.id }.toSet())
        store.markBadgesSeen()
        assertTrue(store.unseenBadges.isEmpty())
    }

    @Test fun playingAnnouncesNewPins() {
        val store = ProgressStore(null, ProgressData())
        store.recordLevel(1, 0)
        assertEquals(listOf("first_knot"), store.newBadges.map { it.id })
    }

    @Test fun awardOnlyMomentsAndOnlyOnce() {
        val store = ProgressStore(null, ProgressData())
        assertFalse(store.award("first_knot"))
        assertFalse(store.award("nope"))
        assertTrue(store.award(Badges.nightOwl))
        assertFalse(store.award(Badges.nightOwl))
        assertEquals(listOf(Badges.nightOwl), store.newBadges.map { it.id })
    }

    @Test fun moments() {
        val istanbul = ZoneId.of("Europe/Istanbul")
        val night = utcDate(2026, 12, 12, 0, 30)
        var ids = Badges.moments(6, 6, 90, 1, true, false, null, night, istanbul)
        assertEquals(listOf(Badges.nightOwl), ids)
        ids = Badges.moments(6, 6, 90, 1, true, false, null, utcDate(2026, 12, 12, 9), istanbul)
        assertTrue(ids.isEmpty())
        val noon = utcDate(2026, 12, 12, 12)
        fun at(rows: Int, seconds: Int, needles: Int, first: Boolean = true) =
            Badges.moments(rows, rows, seconds, needles, first, false, null, noon, utc)
        assertEquals(listOf(Badges.lightning), at(7, 15, 0))
        assertEquals(listOf(Badges.lightning), at(8, 12, 0))
        assertEquals(emptyList<String>(), at(7, 16, 0))
        assertEquals(emptyList<String>(), at(6, 10, 0))
        assertEquals(emptyList<String>(), at(7, 12, 1))
        assertEquals(emptyList<String>(), at(7, 12, 0, first = false))
        assertEquals(listOf(Badges.patience), at(7, 600, 0))
        assertEquals(emptyList<String>(), at(7, 700, 2))
        assertEquals(listOf(Badges.lastHole), Badges.moments(6, 6, 40, 0, true, true, null, noon, utc))
    }

    @Test fun dailyEdges() {
        val key = PurlTime.dayKey(utcDate(2026, 12, 12), utc)
        fun daily(h: Int, m: Int, k: String = key) = Badges.moments(6, 6, 80, 0, true, false, k, utcDate(2026, 12, 12, h, m), utc)
        assertEquals(listOf(Badges.earlyBird), daily(0, 3))
        assertEquals(listOf(Badges.lastMinute), daily(23, 56))
        assertEquals(emptyList<String>(), daily(12, 0))
        val yesterday = PurlTime.dayKey(utcDate(2026, 12, 11), utc)
        assertEquals(emptyList<String>(), daily(0, 3, yesterday))
    }

    @Test fun goldQuiltNeedsAWholeChapter() {
        var data = ProgressData(flawless = (25..47).toSet())
        assertFalse(Badges.stats(data).goldQuilt)
        data = data.copy(flawless = data.flawless + 48)
        assertTrue(Badges.stats(data).goldQuilt)
    }

    @Test fun secretsEarnTheDetectiveCap() {
        val store = ProgressStore(null, ProgressData())
        val cap = SewingBox.detectiveCap
        assertFalse(store.owns(cap))
        for (badge in Badges.secrets) if (badge.rule is com.keremsekerci.purl.story.BadgeRule.Event) store.award(badge.id)
        assertFalse(store.owns(cap))
        val data = store.data.copy(
            daily = mapOf("2026-12-01" to DailyResult(70, 0, true)),
            kittenPets = Badges.kittenPetsNeeded,
            tunePlays = Badges.tunePlaysNeeded,
            level = 300,
            noNeedleSolves = 10,
            sewing = store.data.sewing + setOf("needle.brass", "buttons.wood", "kitten.scarf"),
            equipped = mapOf("needle" to "needle.brass", "buttons" to "buttons.wood", "kitten" to "kitten.scarf"),
        )
        val full = ProgressStore(null, data)
        assertEquals(12, Badges.secretsFound(full.data.badges))
        assertTrue(full.owns(cap))
        assertEquals(28, SewingBox.all.size)
        assertFalse(SewingBox.items(SewingSlot.kitten).contains(cap))
        assertTrue(SewingBox.shown(SewingSlot.kitten).contains(cap))
    }

    @Test fun weeksStartMondayUtc() {
        assertEquals("2026-12-14", PurlTime.weekKey(utcDate(2026, 12, 14, 0, 1)))
        assertEquals("2026-12-14", PurlTime.weekKey(utcDate(2026, 12, 20, 23, 59)))
        assertEquals("2026-12-07", PurlTime.weekKey(utcDate(2026, 12, 13, 23, 59)))
    }

    @Test fun gameCenterPercent() {
        val stats = com.keremsekerci.purl.story.BadgeStats(levelsDone = 50)
        val hundred = Badges.find("levels_100")!!
        assertEquals(50.0, Badges.percent(hundred, false, stats), 0.01)
        assertEquals(100.0, Badges.percent(hundred, true, stats), 0.01)
        val secret = Badges.find("cat_nap")!!
        assertEquals(0.0, Badges.percent(secret, false, com.keremsekerci.purl.story.BadgeStats(kittenPets = 5)), 0.01)
    }
}

class MonetizationTests {
    @Test fun interstitialPolicy() {
        assertFalse(AdPolicy.interstitialAllowed(10, false, 600, 5))
        assertTrue(AdPolicy.interstitialAllowed(11, false, 120, 2))
        assertFalse(AdPolicy.interstitialAllowed(11, false, 119, 2))
        assertFalse(AdPolicy.interstitialAllowed(40, false, 600, 1))
        assertFalse(AdPolicy.interstitialAllowed(50, true, 600, 5))
    }

    @Test fun adsWaitForTrackingDecision() {
        assertFalse(AdPolicy.mayStartAds(AdPolicy.TrackingConsent.notDetermined))
        assertTrue(AdPolicy.mayStartAds(AdPolicy.TrackingConsent.authorized))
        assertTrue(AdPolicy.mayStartAds(AdPolicy.TrackingConsent.denied))
        assertTrue(AdPolicy.allowsPersonalizedAds(AdPolicy.TrackingConsent.authorized))
        assertFalse(AdPolicy.allowsPersonalizedAds(AdPolicy.TrackingConsent.denied))
    }

    @Test fun freshness() {
        assertFalse(AdPolicy.preloadsInterstitial(9, false))
        assertTrue(AdPolicy.preloadsInterstitial(10, false))
        assertFalse(AdPolicy.preloadsInterstitial(30, true))
        val loaded = Instant.EPOCH
        assertTrue(AdPolicy.isFresh(loaded, loaded.plusSeconds(54 * 60)))
        assertFalse(AdPolicy.isFresh(loaded, loaded.plusSeconds(55 * 60)))
    }

    @Test fun productIdsAndScore() {
        assertEquals(95, PlayGames.leaderboardScore(95, 0))
        assertEquals(155, PlayGames.leaderboardScore(95, 2))
        assertEquals(1, PlayGames.leaderboardScore(0, 0))
        assertEquals("com.keremsekerci.snakedoku.daily_time", PlayGames.DAILY_BOARD)
        assertEquals("com.keremsekerci.purl.noads", Products.NO_ADS)
        assertEquals("com.keremsekerci.purl", "com.keremsekerci.purl")
    }

    @Test fun dailyDayFollowsUtc() {
        val late = Instant.parse("2026-12-04T22:30:00Z")
        assertEquals("2026-12-04", PurlTime.dayKey(late))
        assertEquals("2026-12-05", PurlTime.dayKey(Instant.parse("2026-12-05T00:00:01Z")))
        assertEquals("2027-01-31", PurlTime.dayKey(PurlTime.dateFromKey("2027-01-31")!!))
    }
}

class EngagementTests {
    @Test fun reminderPlanCountsFromTheLastVisit() {
        val zone = ZoneId.of("Europe/Istanbul")
        val morning = LocalDateTime.of(2026, 12, 8, 8, 0).atZone(zone).toInstant()
        val open = Reminders.plan(Reminders.Context(), morning, 19, zone)
        assertEquals(listOf(Reminders.Kind.daily, Reminders.Kind.daily, Reminders.Kind.cat, Reminders.Kind.quilt, Reminders.Kind.chapter, Reminders.Kind.last), open.map { it.kind })
        assertEquals(listOf(8, 9, 10, 11, 13, 15), open.map { it.date.atZone(zone).dayOfMonth })
        assertTrue(open.all { it.date.atZone(zone).hour == 19 })
        val solved = Reminders.Context(solvedToday = true, patchesToMemory = 3)
        val after = Reminders.plan(solved, morning, 19, zone)
        assertEquals(listOf(Reminders.Kind.daily, Reminders.Kind.cat, Reminders.Kind.chapter, Reminders.Kind.quilt, Reminders.Kind.last), after.map { it.kind })
        assertEquals(9, after[0].date.atZone(zone).dayOfMonth)
    }

    @Test fun streakNudgeComesBeforeThePatchCloses() {
        val risky = Reminders.Context(streak = 3)
        val istanbul = ZoneId.of("Europe/Istanbul")
        val morning = LocalDateTime.of(2026, 12, 8, 8, 0).atZone(istanbul).toInstant()
        val first = Reminders.plan(risky, morning, 19, istanbul)[0]
        assertEquals(Reminders.Kind.streak, first.kind)
        assertEquals(20, first.date.atZone(istanbul).hour)
        assertEquals(8, first.date.atZone(istanbul).dayOfMonth)
        val la = ZoneId.of("America/Los_Angeles")
        val laMorning = LocalDateTime.of(2026, 12, 8, 8, 0).atZone(la).toInstant()
        val laFirst = Reminders.plan(risky, laMorning, 19, la)[0]
        assertEquals(Reminders.Kind.streak, laFirst.kind)
        assertEquals(13, laFirst.date.atZone(la).hour)
        assertTrue(laFirst.date.isBefore(Reminders.dailyReset(laMorning)))
    }

    @Test fun reviewAfterAnEarlyGoldStitch() {
        ReviewMoments.prefs = MemoryStore()
        assertFalse(ReviewMoments.shouldAskAfterLevel(5, true))
        assertFalse(ReviewMoments.shouldAskAfterLevel(9, false))
        assertTrue(ReviewMoments.shouldAskAfterLevel(9, true))
        assertFalse(ReviewMoments.shouldAskAfterLevel(12, true))
    }

    @Test fun reminderHourFollowsThePlayer() {
        assertEquals(19, Reminders.preferredHour(emptyList()))
        assertEquals(9, Reminders.preferredHour(listOf(8, 8, 8)))
        assertEquals(21, Reminders.preferredHour(listOf(23, 22)))
        assertEquals(12, Reminders.preferredHour(listOf(10, 20, 12)))
    }

    @Test fun reminderCopyNamesTheMemory() {
        val text = Reminders.copy(Reminders.Kind.chapter, Reminders.Context(patchesToMemory = 1, chapterTitle = "Grandpa's boat"), Instant.now())
        assertTrue(text.first.isNotEmpty())
        assertTrue(text.second.contains("Grandpa's boat"))
    }

    @Test fun blinkOnlyWhileIdle() {
        val blink = 978307200.0 + 8.1
        val open = 978307200.0 + 9.0
        assertEquals(PurlMood.blink, BoardMood.mood(PurlMood.normal, blink, true))
        assertEquals(PurlMood.normal, BoardMood.mood(PurlMood.normal, open, true))
        assertEquals(PurlMood.normal, BoardMood.mood(PurlMood.normal, blink, false))
        assertEquals(PurlMood.tangled, BoardMood.mood(PurlMood.tangled, blink, true))
    }

    @Test fun shareLinkPointsAtPlay() {
        assertEquals("https://play.google.com/store/apps/details?id=com.keremsekerci.purl", AppLinks.playStore)
    }

    @Test fun eventLinkOpensSewingBox() {
        assertEquals(DeepLink.Target.sewingBox, DeepLink.route("purlyarn://sewing-box"))
        assertEquals(DeepLink.Target.sewingBox, DeepLink.route("PURLYARN://Sewing-Box"))
        assertEquals(DeepLink.Target.album, DeepLink.route("purlyarn://album"))
        assertNull(DeepLink.route("purlyarn://unknown"))
        assertNull(DeepLink.route("https://example.com/sewing-box"))
    }
}

class AnalyticsTests {
    @Test fun offUnderUnitTests() {
        Analytics.start()
        assertFalse(Analytics.isOn)
        Track.levelStarted(1, "intro")
    }

    @Test fun levelSampling() {
        assertTrue((1..100).all { Track.sampled(it) })
        assertFalse(Track.sampled(101))
        assertTrue(Track.sampled(110))
        assertEquals(90, (101..1000).count { Track.sampled(it) })
    }
}

class LocalizationTests {
    private val languages = listOf("tr", "de", "fr", "es", "ja", "ko")

    @Test fun everyLanguageShips() {
        assertTrue(table("values").size > 150)
        for (lang in languages) assertTrue(lang, table("values-$lang").size > 150)
    }

    @Test fun runtimeKeysAreTranslated() {
        val keys = Chapter.STORY + Yarn.all.map { it.name } + SewingBox.everything.map { it.name } +
            Prologue.captions + Memories.captions.values.flatten() +
            Badges.all.flatMap { listOf(it.title, it.detail) + listOfNotNull(it.hint) }
        for (lang in languages) {
            val strings = table("values-$lang")
            for (key in keys) assertTrue("$lang: $key", strings.containsKey(resourceName(key)))
        }
    }

    @Test fun formatSpecifiersMatch() {
        val en = table("values")
        val pattern = Regex("%(?:\\d+\\$)?([ds])")
        fun specs(s: String) = pattern.findAll(s).map { it.groupValues[1] }.sorted().toList()
        for (lang in languages) {
            val strings = table("values-$lang")
            for ((name, value) in strings) {
                assertEquals(lang + " " + name, specs(en[name] ?: ""), specs(value))
            }
        }
    }

    @Test fun androidStoreCopyDoesNotMentionApple() {
        val names = listOf("no_ads_stays_with_account", "no_ads_payment_charged", "no_ads_restore_none")
        val folders = listOf("values") + languages.map { "values-$it" }
        for (folder in folders) {
            val strings = table(folder, "android_store.xml")
            for (name in names) {
                val value = strings[name]
                assertNotNull("$folder $name", value)
                assertFalse("$folder $value", value!!.contains("Apple"))
                assertTrue("$folder $value", value.contains("Google"))
            }
        }
    }

    @Test fun glossaryNamesStay() {
        for (lang in languages) {
            val strings = table("values-$lang")
            assertTrue(strings[resourceName("Ads are off. Thank you for supporting Purl.")]!!.contains("Purl"))
            assertTrue(strings[resourceName("New: Nine's sewing box")]!!.contains("Nine"))
        }
    }

    @Test fun turkishKickerUsesDottedCapitalI() {
        assertEquals("BÖLÜM İKİ", "bölüm iki".kicker(Locale("tr")))
    }

    @Test fun weekdayLettersStartOnMonday() {
        assertEquals(listOf("M", "T", "W", "T", "F", "S", "S"), PurlTime.weekdayLetters(Locale.ENGLISH))
        assertEquals("月", PurlTime.weekdayLetters(Locale.JAPANESE).first())
        assertEquals(7, PurlTime.weekdayLetters(Locale.KOREAN).size)
    }

    @Test fun missingKeyIsAbsentFromTheIndex() {
        assertNull(L10nIndex.ids["Not a real key"])
    }

    @Test fun guideAndPoint() {
        val store = packs()
        for (n in 1..3) {
            val puzzle = store.level(n)!!
            val guide = PatchDesign.tutorialGuide(puzzle)
            assertEquals(puzzle.startCell, guide.first())
            assertTrue(guide.size > 1)
            assertTrue(guide.size <= 6)
            assertEquals(puzzle.solution.take(guide.size), guide)
        }
        val points = listOf(Pt(0.0, 0.0), Pt(10.0, 0.0), Pt(10.0, 10.0))
        assertEquals(Pt(0.0, 0.0), TutorialHand.point(points, 0.0))
        assertEquals(Pt(10.0, 0.0), TutorialHand.point(points, 0.5))
        assertEquals(Pt(10.0, 5.0), TutorialHand.point(points, 0.75))
        assertEquals(Pt(10.0, 10.0), TutorialHand.point(points, 1.0))
    }

    private fun resourceName(key: String): String {
        val digest = java.security.MessageDigest.getInstance("SHA-1").digest(key.toByteArray())
        return "s_" + digest.joinToString("") { "%02x".format(it) }.take(10)
    }

    private fun table(folder: String, fileName: String = "strings.xml"): Map<String, String> {
        val file = File("src/main/res/$folder/$fileName")
        val doc = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(file)
        val out = HashMap<String, String>()
        val nodes = doc.getElementsByTagName("string")
        for (i in 0 until nodes.length) {
            val el = nodes.item(i) as Element
            out[el.getAttribute("name")] = el.textContent
        }
        return out
    }
}

class MonthQuiltTests {
    @Test fun calendarLayout() {
        val december = MonthQuilt(2026, 12)
        assertEquals(31, december.dayCount())
        assertEquals(1, december.leadingBlanks())
        val february = MonthQuilt(2027, 2)
        assertEquals(28, february.dayCount())
        assertEquals(0, february.leadingBlanks())
        assertEquals("2026-12-05", december.key(5))
        assertEquals(MonthQuilt(2027, 3), MonthQuilt.fromDayKey("2027-03-09"))
    }

    @Test fun monthsNewestFirst() {
        val results = mapOf(
            "2026-11-30" to DailyResult(60, 0),
            "2026-12-02" to DailyResult(60, 0),
            "2026-12-03" to DailyResult(60, 0),
        )
        val zone = ZoneId.of("Europe/Istanbul")
        val today = LocalDate.of(2027, 1, 2).atTime(12, 0).atZone(zone).toInstant()
        val months = MonthQuilt.months(results, today, zone)
        assertEquals(listOf("2027-01", "2026-12", "2026-11"), months.map { it.id })
        assertEquals(2, MonthQuilt(2026, 12).stitched(results))
    }

    @Test fun everyDayKeyHasAPuzzle() {
        val store = packs()
        assertNotNull(store.daily("2026-12-05"))
        assertNotNull(store.daily("2027-06-15"))
        assertNull(store.daily("not-a-day"))
    }
}

private fun packs(): PackStore {
    val dir = File("src/main/assets")
    return PackStore.decode(File(dir, "levels.json").readText(), File(dir, "daily.json").readText())
}
