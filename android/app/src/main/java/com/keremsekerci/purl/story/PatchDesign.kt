package com.keremsekerci.purl.story

import com.keremsekerci.purl.core.PackStore
import com.keremsekerci.purl.core.Puzzle

/** The fabric patch a solved puzzle leaves behind. Same puzzle, same patch, same tune. */
class PatchDesign(
    val id: String,
    val rows: Int,
    val cols: Int,
    val solution: List<Int>,
    val buttons: Map<Int, Int>,
    val run: IntArray,
    val runCount: Int,
    val colorSlots: IntArray,
    val motifs: List<Motif>,
    val palette: List<Long>,
) {
    val colors: List<Long> = colorSlots.map { palette[it] }

    enum class Motif { plain, stripes, dots, check }

    companion object {
        val scale = intArrayOf(60, 62, 64, 67, 69, 72, 74, 76, 79, 81)
        private val cache = HashMap<String, PatchDesign>()

        fun of(puzzle: Puzzle, palette: List<Long>): PatchDesign {
            val runs = runs(puzzle)
            val count = maxOf(1, (runs.maxOrNull() ?: 0) + 1)
            val seed = stableHash(puzzle.id)
            val colorOffset = (seed % 997u).toInt()
            val motifOffset = ((seed / 997u) % 13u).toInt()
            val safe = if (palette.isEmpty()) listOf(0x808080L) else palette
            val slots = IntArray(count) { (colorOffset + it) % safe.size }
            val motifs = List(count) { Motif.entries[(motifOffset + it) % Motif.entries.size] }
            return PatchDesign(puzzle.id, puzzle.rows, puzzle.cols, puzzle.solution, puzzle.numbers, runs, count, slots, motifs, safe)
        }

        fun runs(puzzle: Puzzle): IntArray {
            val out = IntArray(puzzle.cellCount)
            var current = 0
            for ((i, cell) in puzzle.solution.withIndex()) {
                if (cell >= out.size) continue
                out[cell] = current
                if (i > 0 && i < puzzle.solution.lastIndex && puzzle.numbers[cell] != null) current += 1
            }
            return out
        }

        fun melody(puzzle: Puzzle): IntArray {
            val indices = buttonIndices(puzzle)
            if (indices.isEmpty()) return intArrayOf()
            val notes = ArrayList<Int>(indices.size)
            var step = 4
            for ((k, index) in indices.withIndex()) {
                if (k == indices.lastIndex && k > 0) {
                    notes.add(72)
                    break
                }
                notes.add(scale[step])
                val nextIndex = if (k + 1 < indices.size) indices[k + 1] else index
                val runLength = maxOf(0, nextIndex - index)
                var move = runLength % 5 - 2
                if (move == 0) move = if (k % 2 == 0) 1 else -1
                var target = step + move
                if (target > scale.size - 1) target = step - kotlin.math.abs(move)
                if (target < 0) target = step + kotlin.math.abs(move)
                step = minOf(scale.size - 1, maxOf(0, target))
            }
            return notes.toIntArray()
        }

        fun buttonIndices(puzzle: Puzzle): List<Int> {
            val pairs = ArrayList<Pair<Int, Int>>()
            for ((i, cell) in puzzle.solution.withIndex()) {
                val k = puzzle.numbers[cell] ?: continue
                pairs.add(k to i)
            }
            return pairs.sortedBy { it.first }.map { it.second }
        }

        fun tutorialGuide(puzzle: Puzzle, limit: Int = 6): List<Int> {
            val out = ArrayList<Int>()
            for ((i, cell) in puzzle.solution.withIndex()) {
                out.add(cell)
                if (out.size >= limit) break
                if (i > 0 && puzzle.numbers[cell] != null) break
            }
            return out
        }

        /** FNV-1a. Swift's hashValue changes between launches; this does not. */
        fun stableHash(text: String): ULong {
            var hash = 0xcbf29ce484222325uL
            for (byte in text.encodeToByteArray()) {
                hash = hash xor byte.toUByte().toULong()
                hash *= 0x100000001b3uL
            }
            return hash
        }

        fun forLevel(level: Int, packs: PackStore): PatchDesign? {
            val puzzle = packs.level(level) ?: return null
            val key = level.toString()
            cache[key]?.let { return it }
            val design = of(puzzle, Chapter.fromLevel(level).palette)
            cache[key] = design
            return design
        }

        fun forDaily(puzzle: Puzzle, key: String): PatchDesign {
            val cacheKey = "D:$key"
            cache[cacheKey]?.let { return it }
            val month = key.split("-").getOrNull(1)?.toIntOrNull() ?: 1
            val design = of(puzzle, Chapter(month).palette)
            cache[cacheKey] = design
            return design
        }

        fun forDay(key: String, packs: PackStore): PatchDesign? {
            val puzzle = packs.daily(key) ?: return null
            return forDaily(puzzle, key)
        }
    }
}
