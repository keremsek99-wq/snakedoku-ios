package com.keremsekerci.purl.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.keremsekerci.purl.core.PackStore
import com.keremsekerci.purl.core.PathBoard
import com.keremsekerci.purl.core.ProgressStore
import com.keremsekerci.purl.core.PurlTime
import com.keremsekerci.purl.services.PlayGames
import com.keremsekerci.purl.services.PurlMood
import com.keremsekerci.purl.services.Track
import com.keremsekerci.purl.story.Badges
import com.keremsekerci.purl.story.Chapter
import com.keremsekerci.purl.story.PatchDesign
import java.time.Instant

class GameSession(
    val progress: ProgressStore,
    val packs: PackStore,
    val dailyKey: String?,
    startLevel: Int,
) {
    var levelNumber by mutableIntStateOf(startLevel)
    var board by mutableStateOf(initialBoard(startLevel))
    var spools by mutableIntStateOf(3)
    var hintsUsed by mutableIntStateOf(0)
    var reveal by mutableStateOf(0f)
    var hintCells by mutableStateOf(setOf<Int>())
    var flashCell by mutableStateOf<Int?>(null)
    var mood by mutableStateOf(PurlMood.normal)
    var kittenVisible by mutableStateOf(false)
    var showNeedleBox by mutableStateOf(false)
    var showPatch by mutableStateOf(false)
    var showCompact by mutableStateOf(false)
    var showTangleTip by mutableStateOf(false)
    var showChapter by mutableStateOf(false)
    var showMemory by mutableStateOf(false)
    var finalSeconds by mutableStateOf<Int?>(null)
    var revision by mutableIntStateOf(0)
    var startedAt: Instant = Instant.now()
    private var history = ArrayDeque<List<Int>>()
    private var touchStart: List<Int>? = null
    private var pendingCut: Int? = null
    private var tracking = false
    private var prepared = false
    private var tangles = 0
    private var undoneHoles = 0
    private var tangledAtLastHole = false
    private val openedDay = PurlTime.dayKey(Instant.now())

    val isDaily: Boolean get() = dailyKey != null
    val isLateDaily: Boolean get() = dailyKey != null && dailyKey < openedDay
    val solved: Boolean get() = finalSeconds != null
    val locked: Boolean get() = solved || mood == PurlMood.tangled || showNeedleBox || showPatch || showChapter || showMemory
    val flawless: Boolean get() = !isDaily && spools == 3
    val chapter: Chapter get() = Chapter.fromLevel(levelNumber)
    val puzzle get() = board.puzzle

    val design: PatchDesign
        get() = if (dailyKey != null) PatchDesign.forDaily(puzzle, dailyKey)
        else PatchDesign.forLevel(levelNumber, packs) ?: PatchDesign.of(puzzle, chapter.palette)

    val guide: List<Int>
        get() = if (!isDaily && levelNumber <= 3 && !solved) PatchDesign.tutorialGuide(puzzle) else emptyList()

    fun prepare() {
        if (prepared) return
        prepared = true
        if (!isDaily) {
            Track.levelStarted(levelNumber, puzzle.tier.name)
            progress.savedRun(levelNumber)?.let { run ->
                board.restore(run.path)
                spools = run.spools.coerceIn(0, 3)
                bump()
            }
        } else if (dailyKey != null && progress.result(dailyKey) != null) {
            val result = progress.result(dailyKey)!!
            board.applyHint(puzzle.cellCount)
            finalSeconds = result.seconds
            hintsUsed = result.hints
            reveal = 1f
            mood = PurlMood.happy
            showPatch = true
            bump()
        }
    }

    fun touch(cell: Int, first: Boolean) {
        if (locked) return
        if (first && showTangleTip) showTangleTip = false
        if (first) {
            touchStart = board.path.toList()
            pendingCut = null
            if (board.contains(cell) && cell != board.head) {
                tracking = true
                pendingCut = cell
                return
            }
            tracking = cell == board.head || puzzle.canStep(board.head, cell)
            if (!tracking) return
        }
        if (!tracking) return
        val cut = pendingCut
        if (cut != null) {
            if (cell == cut) return
            pendingCut = null
            board.move(cut)
        }
        follow(cell)
        bump()
    }

    fun release() {
        tracking = false
        pendingCut = null
        val start = touchStart
        if (start != null && start != board.path) remember(start)
        touchStart = null
        saveRun()
    }

    private fun follow(target: Int) {
        var guardSteps = 0
        while (board.head != target && guardSteps < 16 && !locked) {
            guardSteps += 1
            val next = if (board.contains(target)) {
                target
            } else {
                val hr = puzzle.row(board.head)
                val hc = puzzle.col(board.head)
                val dr = puzzle.row(target) - hr
                val dc = puzzle.col(target) - hc
                val vertical = puzzle.cell(hr + if (dr > 0) 1 else -1, hc)
                val horizontal = puzzle.cell(hr, hc + if (dc > 0) 1 else -1)
                when {
                    kotlin.math.abs(dr) >= kotlin.math.abs(dc) && dr != 0 ->
                        if (puzzle.canStep(board.head, vertical) || dc == 0) vertical else horizontal
                    dc != 0 -> if (puzzle.canStep(board.head, horizontal) || dr == 0) horizontal else vertical
                    else -> break
                }
            }
            if (!react(board.move(next), next)) break
        }
    }

    private fun react(step: PathBoard.Step, cell: Int): Boolean = when (step) {
        PathBoard.Step.Extended -> {
            hintCells = hintCells - cell
            SoundPlayer.stitch(board.filledFraction)
            checkTangle()
        }
        is PathBoard.Step.ReachedNumber -> {
            hintCells = hintCells - cell
            val notes = PatchDesign.melody(puzzle)
            if (step.number - 1 in notes.indices) SoundPlayer.button(notes[step.number - 1])
            checkTangle()
        }
        PathBoard.Step.Retracted -> true
        PathBoard.Step.Solved -> {
            finish()
            false
        }
        PathBoard.Step.Blocked -> {
            SoundPlayer.blocked()
            if (puzzle.numbers[cell] != null) flashCell = cell
            false
        }
        PathBoard.Step.Ignored -> false
    }

    private fun checkTangle(): Boolean {
        if (!board.isTangled) return true
        beginTangle()
        return false
    }

    fun beginTangle() {
        if (solved || mood == PurlMood.tangled) return
        tracking = false
        mood = PurlMood.tangled
        kittenVisible = true
        SoundPlayer.tangle()
        if (!isDaily) spools = maxOf(0, spools - 1)
        if (board.path.size == puzzle.solution.size - 1) tangledAtLastHole = true
        if (!isDaily && !progress.data.seenTangleTip) {
            progress.markTangleTipSeen()
            showTangleTip = true
        }
        tangles += 1
        progress.recordTangle()
        Track.tangled(if (isDaily) null else levelNumber, spools)
        bump()
    }

    fun finishTangleRewind() {
        board.rewindToLastButton()
        hintCells = emptySet()
        mood = PurlMood.normal
        kittenVisible = false
        saveRun()
        bump()
    }

    fun undo() {
        if (locked) return
        val before = board.path.size
        val previous = history.removeLastOrNull()
        if (previous != null) board.restore(previous) else board.undo()
        Track.undo(if (isDaily) null else levelNumber, board.path.size - before)
        undoneHoles += maxOf(0, before - board.path.size)
        if (undoneHoles >= Badges.undoHoles) progress.award(Badges.regret)
        hintCells = emptySet()
        saveRun()
        bump()
    }

    fun restart() {
        if (locked || board.path.size <= 1) return
        remember(board.path.toList())
        board.reset()
        hintCells = emptySet()
        saveRun()
        bump()
    }

    fun hint(): Boolean {
        if (locked) return false
        if (!progress.useNeedle()) {
            Track.needleBoxEmpty(if (isDaily) null else levelNumber)
            showNeedleBox = true
            bump()
            return false
        }
        Track.needleUsed(if (isDaily) null else levelNumber)
        hintsUsed += 1
        remember(board.path.toList())
        val added = board.applyHint(3)
        hintCells = added.toSet()
        saveRun()
        if (board.isSolved) finish()
        bump()
        return true
    }

    fun finish() {
        if (finalSeconds != null) return
        val seconds = maxOf(1, (Instant.now().epochSecond - startedAt.epochSecond).toInt())
        finalSeconds = seconds
        hintCells = emptySet()
        tracking = false
        mood = PurlMood.happy
        SoundPlayer.solvedTune(PatchDesign.melody(puzzle))
        val firstSolve = if (dailyKey != null) progress.result(dailyKey) == null else levelNumber >= progress.data.level
        if (dailyKey != null) {
            val first = progress.result(dailyKey) == null
            progress.recordDaily(dailyKey, seconds, hintsUsed, isLateDaily)
            if (first && isLateDaily) Track.dailyLate(seconds, hintsUsed)
            else if (first) {
                PlayGames.submitDaily(seconds, hintsUsed)
                Track.dailyCompleted(seconds, hintsUsed, progress.streak())
            }
        } else {
            Track.levelCompleted(levelNumber, seconds, hintsUsed, tangles, flawless)
            if (progress.recordLevel(levelNumber, hintsUsed, flawless)) Track.chapterCompleted(chapter.number)
        }
        PlayGames.levelFinished(puzzle.rows, puzzle.cols, seconds, hintsUsed, firstSolve)
        val moments = Badges.moments(
            puzzle.rows, puzzle.cols, seconds, hintsUsed, firstSolve, tangledAtLastHole,
            if (dailyKey != null && !isLateDaily) dailyKey else null,
        )
        moments.forEach { progress.award(it) }
        reveal = 0f
        bump()
    }

    fun showCardAfterTune(noAds: Boolean, offerDue: Boolean) {
        val full = isDaily || Chapter.isLastPatch(levelNumber) || !progress.newSewing.isEmpty ||
            (!noAds && levelNumber >= 11 && offerDue)
        if (full) showPatch = true else showCompact = true
        bump()
    }

    fun next() {
        if (!isDaily && Chapter.isLastPatch(levelNumber) && !showChapter && !showMemory) {
            showPatch = false
            showCompact = false
            if (com.keremsekerci.purl.story.Memories.has(chapter)) showMemory = true else showChapter = true
            bump()
            return
        }
        load(levelNumber + 1)
    }

    fun load(level: Int) {
        val next = packs.level(level) ?: return
        levelNumber = level
        board = PathBoard(next)
        history.clear()
        spools = 3
        tangles = 0
        undoneHoles = 0
        tangledAtLastHole = false
        Track.levelStarted(level, next.tier.name)
        finalSeconds = null
        hintsUsed = 0
        hintCells = emptySet()
        reveal = 0f
        mood = PurlMood.normal
        kittenVisible = false
        startedAt = Instant.now()
        showTangleTip = false
        showPatch = false
        showCompact = false
        showChapter = false
        showMemory = false
        bump()
    }

    private fun remember(line: List<Int>) {
        if (history.lastOrNull() == line) return
        history.addLast(line)
        while (history.size > 60) history.removeFirst()
    }

    private fun saveRun() {
        if (isDaily || solved) return
        progress.saveRun(levelNumber, board.path.toList(), spools)
    }

    private fun initialBoard(startLevel: Int): PathBoard {
        val puzzle = if (dailyKey != null) {
            packs.daily(dailyKey) ?: packs.levels.first()
        } else {
            packs.level(startLevel) ?: packs.levels.first()
        }
        return PathBoard(puzzle)
    }

    private fun bump() { revision++ }

    fun debugSolve() {
        board.applyHint(puzzle.cellCount)
        finish()
    }

    fun clearFlash() { flashCell = null; bump() }
    fun updateReveal(value: Float) { reveal = value; bump() }
    fun petKitten() { progress.petKitten(); bump() }
    fun replayTune() {
        progress.countTunePlay()
        SoundPlayer.solvedTune(PatchDesign.melody(puzzle))
    }
}
