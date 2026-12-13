package com.keremsekerci.purl.core

import kotlinx.serialization.Serializable

enum class Tier(val labelKey: String) {
    intro("Warm-up"),
    easy("Easy"),
    medium("Medium"),
    hard("Hard"),
    ;

    companion object {
        fun fromRaw(raw: String): Tier? = entries.firstOrNull { it.name == raw }
    }
}

/** Undirected edge between two orthogonally adjacent cells, stored low-high. */
data class Edge(val a: Int, val b: Int) {
    companion object {
        fun between(x: Int, y: Int) = Edge(minOf(x, y), maxOf(x, y))
    }
}

/**
 * One path puzzle: a single line from 1 to the last number, through the numbers
 * in order, filling every cell. Walls block the line between two cells.
 */
data class Puzzle(
    val id: String,
    val tier: Tier,
    val rows: Int,
    val cols: Int,
    val numbers: Map<Int, Int>,
    val walls: Set<Edge>,
    val solution: List<Int>,
    val effort: Int,
) {
    val cellCount: Int get() = rows * cols
    val lastNumber: Int get() = numbers.values.maxOrNull() ?: 0
    val startCell: Int get() = numbers.entries.firstOrNull { it.value == 1 }?.key ?: 0
    val endCell: Int get() = numbers.entries.firstOrNull { it.value == lastNumber }?.key ?: 0

    fun row(cell: Int): Int = cell / cols
    fun col(cell: Int): Int = cell % cols
    fun cell(row: Int, col: Int): Int = row * cols + col
    fun contains(row: Int, col: Int): Boolean = row in 0 until rows && col in 0 until cols

    fun neighbours(cell: Int): List<Int> {
        val r = row(cell)
        val c = col(cell)
        val out = ArrayList<Int>(4)
        if (r > 0) out.add(cell - cols)
        if (r < rows - 1) out.add(cell + cols)
        if (c > 0) out.add(cell - 1)
        if (c < cols - 1) out.add(cell + 1)
        return out
    }

    fun canStep(from: Int, to: Int): Boolean {
        if (from < 0 || to < 0 || from >= cellCount || to >= cellCount || from == to) return false
        val dr = kotlin.math.abs(row(from) - row(to))
        val dc = kotlin.math.abs(col(from) - col(to))
        if (dr + dc != 1) return false
        return Edge.between(from, to) !in walls
    }
}

@Serializable
data class PuzzleRecord(
    val n: Int? = null,
    val date: String? = null,
    val tier: String,
    val r: Int,
    val c: Int,
    val clues: List<List<Int>>,
    val walls: List<List<Int>> = emptyList(),
    val sol: List<Int>,
    val nodes: Int = 0,
) {
    fun puzzle(): Puzzle? {
        val parsed = Tier.fromRaw(tier) ?: return null
        val numbers = buildMap {
            for (pair in clues) {
                if (pair.size == 2) put(pair[0], pair[1])
            }
        }
        val edges = buildSet {
            for (pair in walls) {
                if (pair.size == 2) add(Edge.between(pair[0], pair[1]))
            }
        }
        val id = if (date != null) "D-$date" else "L-${n ?: 0}"
        return Puzzle(id, parsed, r, c, numbers, edges, sol, nodes)
    }
}

@Serializable
data class LevelPackFile(val version: Int = 1, val levels: List<PuzzleRecord> = emptyList())

@Serializable
data class DailyPackFile(val version: Int = 1, val days: List<PuzzleRecord> = emptyList())
