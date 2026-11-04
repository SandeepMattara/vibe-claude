package com.hdc.leicalook.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.dp
import com.hdc.leicalook.engine.CurveMath
import com.hdc.leicalook.model.CURVE_NAMES
import kotlin.math.hypot
import kotlin.math.roundToInt

private val CURVE_COLORS = listOf(Color.White, Color(0xFFFF5252), Color(0xFF4CAF50), Color(0xFF448AFF))
private val IDENTITY = listOf(0 to 0, 255 to 255)

private fun toPairs(flat: List<Int>): List<Pair<Int, Int>> =
    if (flat.size >= 4) List(flat.size / 2) { flat[it * 2] to flat[it * 2 + 1] } else IDENTITY
private fun toFlat(p: List<Pair<Int, Int>>) = p.flatMap { listOf(it.first, it.second) }

/**
 * Đường cong điểm 4 kênh (RGB, R, G, B): giữ yên vào chỗ trống rồi kéo để thêm điểm, giữ yên trên điểm rồi kéo để chỉnh,
 * chạm đúp vào điểm để xoá. Vuốt bình thường vẫn cuộn bảng. [epoch] đổi (chọn filter khác / đặt lại) thì nạp lại từ [curves].
 */
@Composable
fun CurveEditor(curves: List<List<Int>>, epoch: Int, onChange: (List<List<Int>>) -> Unit) {
    var ch by remember { mutableStateOf(0) }
    // bản làm việc cục bộ cho từng kênh: không bị mất điểm khi điểm mới còn nằm trên đường chéo
    val local = remember(epoch) { mutableStateOf(List(4) { toPairs(curves.getOrElse(it) { emptyList() }) }) }
    val pts = local.value[ch]
    val ptsState = rememberUpdatedState(pts)
    val currentCh = rememberUpdatedState(ch)
    val haptic = LocalHapticFeedback.current

    fun commit(list: List<Pair<Int, Int>>) {
        val all = local.value.toMutableList().also { it[currentCh.value] = list }
        local.value = all
        onChange(all.map { if (it == IDENTITY) emptyList() else toFlat(it) })
    }

    Column(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
        ChipChoice("Đường cong điểm", CURVE_NAMES.mapIndexed { i, n -> if (local.value[i] != IDENTITY) "$n •" else n }, ch) { ch = it }
        Canvas(
            Modifier.align(Alignment.CenterHorizontally).size(250.dp).clip(RoundedCornerShape(10.dp)).background(Color(0xFF1C1C1C))
                .pointerInput(ch) {
                    var idx = -1
                    // chỉ khi GIỮ YÊN rồi mới kéo thì mới chỉnh đồ thị; vuốt bình thường vẫn cuộn bảng
                    detectDragGesturesAfterLongPress(
                        onDragStart = { o ->
                            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                            val cur = ptsState.value
                            val w = size.width.toFloat(); val h = size.height.toFloat()
                            var best = -1; var bd = Float.MAX_VALUE
                            cur.forEachIndexed { i, (x, y) ->
                                val d = hypot(x / 255f * w - o.x, (1f - y / 255f) * h - o.y)
                                if (d < bd) { bd = d; best = i }
                            }
                            if (bd < 48f) idx = best
                            else if (cur.size < 16) {
                                val nx = (o.x / w * 255f).roundToInt().coerceIn(1, 254)
                                val ny = ((1f - o.y / h) * 255f).roundToInt().coerceIn(0, 255)
                                val list = (cur.filter { it.first != nx } + (nx to ny)).sortedBy { it.first }
                                idx = list.indexOfFirst { it.first == nx }
                                commit(list)
                            }
                        },
                        onDrag = { change, _ ->
                            change.consume()
                            val cur = ptsState.value.toMutableList()
                            if (idx in cur.indices) {
                                val w = size.width.toFloat(); val h = size.height.toFloat()
                                val lo = if (idx > 0) cur[idx - 1].first + 1 else 0
                                val hi = if (idx < cur.size - 1) cur[idx + 1].first - 1 else 255
                                val nx = (change.position.x / w * 255f).roundToInt().coerceIn(lo, hi)
                                val ny = ((1f - change.position.y / h) * 255f).roundToInt().coerceIn(0, 255)
                                cur[idx] = nx to ny
                                commit(cur)
                            }
                        },
                        onDragEnd = { idx = -1 }, onDragCancel = { idx = -1 },
                    )
                }
                .pointerInput(ch) {
                    detectTapGestures(onDoubleTap = { o ->
                        val cur = ptsState.value
                        val w = size.width.toFloat(); val h = size.height.toFloat()
                        var best = -1; var bd = Float.MAX_VALUE
                        cur.forEachIndexed { i, (x, y) ->
                            val d = hypot(x / 255f * w - o.x, (1f - y / 255f) * h - o.y)
                            if (d < bd) { bd = d; best = i }
                        }
                        if (bd < 48f && cur.size > 2) commit(cur.filterIndexed { i, _ -> i != best })
                    })
                },
        ) {
            val w = size.width; val h = size.height
            for (i in 1..3) {
                drawLine(Color(0xFF333333), Offset(w * i / 4f, 0f), Offset(w * i / 4f, h), 1.5f)
                drawLine(Color(0xFF333333), Offset(0f, h * i / 4f), Offset(w, h * i / 4f), 1.5f)
            }
            drawLine(Color(0xFF444444), Offset(0f, h), Offset(w, 0f), 1.5f)
            val flat = toFlat(pts)
            val path = Path()
            for (s in 0..96) {
                val x = s / 96f * 255f
                val y = CurveMath.eval(flat, x).coerceIn(0f, 255f)
                val px = x / 255f * w; val py = (1f - y / 255f) * h
                if (s == 0) path.moveTo(px, py) else path.lineTo(px, py)
            }
            drawPath(path, CURVE_COLORS[ch], style = Stroke(width = 4f))
            pts.forEach { (x, y) ->
                val c = Offset(x / 255f * w, (1f - y / 255f) * h)
                drawCircle(Color.White, 14f, c); drawCircle(CURVE_COLORS[ch], 9f, c)
            }
        }
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text("Giữ yên rồi kéo: thêm/chỉnh điểm · Chạm đúp vào điểm: xoá · Vuốt thường: cuộn bảng", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
            TextButton(onClick = { commit(IDENTITY) }, enabled = pts != IDENTITY) { Text("Đặt lại kênh") }
        }
    }
}
