package com.keremsekerci.purl.core

/** The player's line on one puzzle. Pure logic: no UI. */
class PathBoard(val puzzle: Puzzle) {
    sealed class Step {
        data object Extended : Step()
        data class ReachedNumber(val number: Int) : Step()
        data object Retracted : Step()
        data object Solved : Step()
        data object Ignored : Step()
        data object Blocked : Step()
    }

    var path: MutableList<Int> = mutableListOf(puzzle.startCell)
        private set
    private val onPath = BooleanArray(puzzle.cellCount).also { it[puzzle.startCell] = true }

    val head: Int get() = path.last()

    val reachedNumber: Int
        get() {
            var best = 0
            for (cell in path) {
                val k = puzzle.numbers[cell]
                if (k != null && k > best) best = k
            }
            return best
        }

    val isSolved: Boolean get() = path.size == puzzle.cellCount && head == puzzle.endCell

    val filledFraction: Double get() = path.size.toDouble() / puzzle.cellCount.toDouble()

    fun contains(cell: Int): Boolean = cell in onPath.indices && onPath[cell]

    fun indexOf(cell: Int): Int? {
        val i = path.indexOf(cell)
        return if (i >= 0) i else null
    }

    fun canEnter(cell: Int): Boolean {
        if (cell < 0 || cell >= puzzle.cellCount || onPath[cell] || isSolved) return false
        if (!puzzle.canStep(head, cell)) return false
        val k = puzzle.numbers[cell]
        if (k != null && k != reachedNumber + 1) return false
        if (cell == puzzle.endCell && path.size + 1 != puzzle.cellCount) return false
        return true
    }

    val isTangled: Boolean
        get() {
            if (isSolved) return false
            return puzzle.neighbours(head).none { canEnter(it) }
        }

    val lastButtonBeforeHead: Int
        get() {
            var i = path.size - 2
            while (i > 0) {
                if (puzzle.numbers[path[i]] != null) return i
                i -= 1
            }
            return 0
        }

    fun rewindToLastButton(): Int {
        val before = path.size
        truncate(lastButtonBeforeHead + 1)
        return before - path.size
    }

    fun restore(saved: List<Int>) {
        reset()
        if (saved.firstOrNull() != puzzle.startCell) return
        for (cell in saved.drop(1)) {
            val step = move(cell)
            if (step is Step.Ignored || step is Step.Blocked || step is Step.Retracted) break
        }
    }

    fun move(cell: Int): Step {
        if (cell < 0 || cell >= puzzle.cellCount || cell == head) return Step.Ignored
        if (onPath[cell]) {
            val i = indexOf(cell) ?: return Step.Ignored
            truncate(i + 1)
            return Step.Retracted
        }
        if (isSolved) return Step.Ignored
        if (!puzzle.canStep(head, cell)) return Step.Ignored
        val number = puzzle.numbers[cell]
        if (number != null && number != reachedNumber + 1) return Step.Blocked
        if (cell == puzzle.endCell && path.size + 1 != puzzle.cellCount) return Step.Blocked
        path.add(cell)
        onPath[cell] = true
        if (isSolved) return Step.Solved
        if (number != null) return Step.ReachedNumber(number)
        return Step.Extended
    }

    fun truncate(count: Int) {
        val keep = maxOf(1, minOf(count, path.size))
        while (path.size > keep) {
            val removed = path.removeAt(path.lastIndex)
            onPath[removed] = false
        }
    }

    fun undo() {
        truncate(path.size - 1)
    }

    fun reset() {
        truncate(1)
    }

    val correctPrefix: Int
        get() {
            var i = 0
            while (i < path.size && i < puzzle.solution.size && path[i] == puzzle.solution[i]) i++
            return i
        }

    fun applyHint(steps: Int): List<Int> {
        truncate(correctPrefix)
        val added = ArrayList<Int>()
        while (added.size < steps && path.size < puzzle.solution.size) {
            val next = puzzle.solution[path.size]
            path.add(next)
            onPath[next] = true
            added.add(next)
        }
        return added
    }

    companion object {
        fun demoTangle(puzzle: Puzzle, minimumLength: Int = 10): PathBoard? {
            if (puzzle.solution.size <= 4) return null
            for (prefix in 3 until puzzle.solution.size - 2) {
                val board = PathBoard(puzzle)
                for (cell in puzzle.solution.subList(1, prefix)) board.move(cell)
                var guardSteps = 0
                while (!board.isTangled && !board.isSolved && guardSteps < puzzle.cellCount) {
                    guardSteps += 1
                    val options = puzzle.neighbours(board.head).filter { board.canEnter(it) }
                    val onSolution = if (board.path.size < puzzle.solution.size) puzzle.solution[board.path.size] else -1
                    val next = options.firstOrNull { it != onSolution } ?: options.firstOrNull() ?: break
                    board.move(next)
                }
                if (board.isTangled && board.path.size >= minimumLength) return board
            }
            return null
        }
    }
}
