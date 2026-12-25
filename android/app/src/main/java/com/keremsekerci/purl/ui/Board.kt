package com.keremsekerci.purl.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.sp
import com.keremsekerci.purl.core.Puzzle
import com.keremsekerci.purl.services.PurlMood
import com.keremsekerci.purl.story.PatchDesign
import com.keremsekerci.purl.story.Yarn

@Composable
fun Board(
    puzzle: Puzzle,
    path: List<Int>,
    reveal: Float,
    design: PatchDesign?,
    hintCells: Set<Int>,
    flashCell: Int?,
    mood: PurlMood,
    yarn: Yarn,
    buttonHex: Long?,
    buttonAccent: Long?,
    buttonInkLight: Boolean,
    enabled: Boolean,
    onTouch: (Int, Boolean) -> Unit,
    onRelease: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val measurer = rememberTextMeasurer()
    Canvas(
        modifier
            .fillMaxWidth()
            .aspectRatio(puzzle.cols / puzzle.rows.toFloat())
            .pointerInput(puzzle.id, enabled) {
                    if (!enabled) return@pointerInput
                    awaitEachGesture {
                        val down = awaitFirstDown()
                        val unitPx = size.width / puzzle.cols
                        fun cellAt(offset: Offset): Int? {
                            val col = (offset.x / unitPx).toInt()
                            val row = (offset.y / unitPx).toInt()
                            return if (puzzle.contains(row, col)) puzzle.cell(row, col) else null
                        }
                        cellAt(down.position)?.let { onTouch(it, true) }
                        while (true) {
                            val event = awaitPointerEvent()
                            val change = event.changes.firstOrNull() ?: break
                            if (!change.pressed) {
                                onRelease()
                                break
                            }
                            cellAt(change.position)?.let { onTouch(it, false) }
                            change.consume()
                        }
                    }
            },
    ) {
        val unitPx = size.width / puzzle.cols
        val height = unitPx * puzzle.rows
        drawBoard(
            puzzle, path, reveal, design, hintCells, flashCell, mood, yarn,
            buttonHex, buttonAccent, buttonInkLight, unitPx, height, measurer,
        )
    }
}

private fun DrawScope.drawBoard(
    puzzle: Puzzle,
    path: List<Int>,
    reveal: Float,
    design: PatchDesign?,
    hintCells: Set<Int>,
    flashCell: Int?,
    mood: PurlMood,
    yarn: Yarn,
    buttonHex: Long?,
    buttonAccent: Long?,
    buttonInkLight: Boolean,
    unit: Float,
    height: Float,
    measurer: androidx.compose.ui.text.TextMeasurer,
) {
    val width = unit * puzzle.cols
    val cloth = Path().apply { addRoundRect(androidx.compose.ui.geometry.RoundRect(0f, 0f, width, height, androidx.compose.ui.geometry.CornerRadius(unit * 0.3f))) }
    drawPath(cloth, PurlColors.linen)
    val onLine = path.toSet()
    clipPath(cloth) {
        if (reveal > 0f && design != null) {
            val shown = (path.size * reveal.coerceIn(0f, 1f)).toInt()
            for (cell in path.take(shown)) {
                if (cell >= design.run.size) continue
                val run = design.run[cell]
                val rect = cellRect(puzzle, cell, unit)
                fabric(rect, hex(design.colors[run]), design.motifs[run])
            }
        }
    }
    val hr = unit * 0.05f
    for (cell in 0 until puzzle.cellCount) {
        if (onLine.contains(cell) || puzzle.numbers[cell] != null) continue
        val c = center(puzzle, cell, unit)
        drawCircle(PurlColors.hole, hr, c)
    }
    for (cell in hintCells) {
        val rect = cellRect(puzzle, cell, unit).inflate(unit * -0.08f)
        drawRoundRect(PurlColors.button.copy(alpha = 0.32f), rect.topLeft, rect.size, androidx.compose.ui.geometry.CornerRadius(unit * 0.2f))
    }
    val seams = Path()
    val e = unit * 0.08f
    for (edge in puzzle.walls) {
        val r = puzzle.row(edge.a).toFloat()
        val c = puzzle.col(edge.a).toFloat()
        if (edge.b == edge.a + 1) {
            seams.moveTo((c + 1) * unit, r * unit + e)
            seams.lineTo((c + 1) * unit, (r + 1) * unit - e)
        } else {
            seams.moveTo(c * unit + e, (r + 1) * unit)
            seams.lineTo((c + 1) * unit - e, (r + 1) * unit)
        }
    }
    drawPath(seams, PurlColors.seam, style = Stroke(unit * 0.08f, cap = StrokeCap.Round, pathEffect = PathEffect.dashPathEffect(floatArrayOf(unit * 0.14f, unit * 0.1f))))
    if (path.size > 1) {
        val line = Path()
        val start = center(puzzle, path[0], unit)
        line.moveTo(start.x, start.y)
        for (cell in path.drop(1)) {
            val p = center(puzzle, cell, unit)
            line.lineTo(p.x, p.y)
        }
        val fade = 1f - reveal.coerceIn(0f, 1f) * 0.92f
        drawPath(line, hex(yarn.darkHex).copy(alpha = fade), style = Stroke(unit * 0.56f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        drawPath(line, hex(yarn.mainHex).copy(alpha = fade), style = Stroke(unit * 0.46f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        drawPath(
            line, hex(yarn.lightHex).copy(alpha = fade),
            style = Stroke(unit * 0.12f, cap = StrokeCap.Round, pathEffect = PathEffect.dashPathEffect(floatArrayOf(unit * 0.1f, unit * 0.18f))),
        )
    }
    for ((cell, number) in puzzle.numbers) {
        val p = center(puzzle, cell, unit)
        val r = unit * 0.3f
        val sewn = onLine.contains(cell)
        var fill = if (sewn) PurlColors.sewn else hex(buttonHex ?: 0xD9A441)
        var rim = if (sewn) PurlColors.sewnDark else hex(buttonAccent ?: 0xA87A22)
        var ink = if (sewn) Color.White else if (buttonHex != null && !buttonInkLight) Color.White else PurlColors.buttonText
        if (reveal > 0f) {
            fill = PurlColors.thread
            rim = PurlColors.dash
            ink = PurlColors.buttonText
        }
        if (flashCell == cell) {
            fill = PurlColors.rose
            rim = PurlColors.yarnDark
            ink = Color.White
        }
        drawCircle(fill, r, p)
        drawCircle(rim, r, p, style = Stroke(unit * 0.04f))
        val layout = measurer.measure("$number", TextStyle(color = ink, fontSize = (unit * 0.28f).sp, fontWeight = FontWeight.ExtraBold))
        drawText(layout, topLeft = Offset(p.x - layout.size.width / 2f, p.y - layout.size.height / 2f))
    }
    if (path.size > 1 && reveal < 1f) {
        val head = center(puzzle, path.last(), unit)
        drawCircle(hex(yarn.mainHex), unit * 0.38f, head)
        drawCircle(hex(yarn.darkHex), unit * 0.38f, head, style = Stroke(unit * 0.05f))
        val eye = if (mood == PurlMood.tangled) PurlColors.ink else PurlColors.thread
        drawCircle(eye, unit * 0.08f, Offset(head.x - unit * 0.12f, head.y - unit * 0.04f))
        drawCircle(eye, unit * 0.08f, Offset(head.x + unit * 0.12f, head.y - unit * 0.04f))
        if (mood == PurlMood.happy) {
            drawArc(PurlColors.ink, 20f, 140f, false, Offset(head.x - unit * 0.12f, head.y), Size(unit * 0.24f, unit * 0.16f), style = Stroke(unit * 0.03f))
        }
    }
}

private fun center(puzzle: Puzzle, cell: Int, unit: Float) =
    Offset((puzzle.col(cell) + 0.5f) * unit, (puzzle.row(cell) + 0.5f) * unit)

private fun cellRect(puzzle: Puzzle, cell: Int, unit: Float) =
    androidx.compose.ui.geometry.Rect(puzzle.col(cell) * unit, puzzle.row(cell) * unit, (puzzle.col(cell) + 1) * unit, (puzzle.row(cell) + 1) * unit)

private fun androidx.compose.ui.geometry.Rect.inflate(delta: Float) =
    androidx.compose.ui.geometry.Rect(left - delta, top - delta, right + delta, bottom + delta)

private val androidx.compose.ui.geometry.Rect.topLeft get() = Offset(left, top)
private val androidx.compose.ui.geometry.Rect.size get() = Size(width, height)

private fun DrawScope.fabric(rect: androidx.compose.ui.geometry.Rect, color: Color, motif: PatchDesign.Motif) {
    drawRect(color, rect.topLeft, rect.size)
    when (motif) {
        PatchDesign.Motif.plain -> Unit
        PatchDesign.Motif.stripes -> {
            val path = Path()
            var t = -rect.width
            while (t < rect.width) {
                path.moveTo(rect.left + t, rect.bottom)
                path.lineTo(rect.left + t + rect.width, rect.top)
                t += rect.width / 4f
            }
            drawPath(path, Color.White.copy(alpha = 0.2f), style = Stroke(maxOf(0.6f, rect.width * 0.07f)))
        }
        PatchDesign.Motif.dots -> {
            val r = maxOf(0.6f, rect.width * 0.07f)
            for ((fx, fy) in listOf(0.25f to 0.25f, 0.75f to 0.25f, 0.5f to 0.5f, 0.25f to 0.75f, 0.75f to 0.75f)) {
                drawCircle(Color.White.copy(alpha = 0.3f), r, Offset(rect.left + rect.width * fx, rect.top + rect.height * fy))
            }
        }
        PatchDesign.Motif.check -> {
            drawRect(Color.Black.copy(alpha = 0.1f), rect.topLeft, Size(rect.width / 2, rect.height / 2))
            drawRect(Color.Black.copy(alpha = 0.1f), Offset(rect.center.x, rect.center.y), Size(rect.width / 2, rect.height / 2))
        }
    }
}
