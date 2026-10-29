package com.leicalook.app.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculateCentroid
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.PointerEventTimeoutCancellationException
import androidx.compose.ui.input.pointer.positionChanged
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.unit.IntSize
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/** Trạng thái zoom/di chuyển; có thể chia sẻ để hiển thị % zoom hoặc đặt lại. */
class ZoomState(val maxZoom: Float = 12f) {
    var scale by mutableFloatStateOf(1f)
    var offset by mutableStateOf(Offset.Zero)
    var box by mutableStateOf(IntSize.Zero)

    fun reset() { scale = 1f; offset = Offset.Zero }

    /** Giới hạn dịch chuyển sao cho ảnh không bị kéo ra khỏi khung. */
    fun clamp(o: Offset, s: Float): Offset {
        val mx = max(0f, (s - 1f) * box.width / 2f); val my = max(0f, (s - 1f) * box.height / 2f)
        return Offset(o.x.coerceIn(-mx, mx), o.y.coerceIn(-my, my))
    }

    /** Zoom quanh điểm [focus] (toạ độ trong khung, gốc ở tâm). */
    fun zoomBy(factor: Float, focus: Offset, pan: Offset = Offset.Zero) {
        val ns = (scale * factor).coerceIn(1f, maxZoom)
        val f = ns / scale
        val no = (offset - focus) * f + focus + pan
        scale = ns; offset = clamp(no, ns)
    }
}

/**
 * Ảnh có thể chụm để zoom, kéo để di chuyển, chạm đúp để phóng/thu.
 * [onTap] trả về toạ độ chạm đã quy đổi về toạ độ ảnh chuẩn hoá (0..1) hoặc null nếu chạm ngoài ảnh.
 */
@Composable
fun ZoomableImage(
    bitmap: ImageBitmap,
    state: ZoomState,
    modifier: Modifier = Modifier,
    onTap: ((Float, Float) -> Unit)? = null,
    overlay: @Composable () -> Unit = {},
) {
    val tapCb = rememberUpdatedState(onTap)
    Box(
        modifier
            .fillMaxSize()
            .onSizeChanged { state.box = it }
            .pointerInput(Unit) {
                // chụm 2 ngón / kéo khi đã zoom; 1 ngón khi chưa zoom thì nhường cho cuộn/tap
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false)
                    do {
                        val ev = awaitPointerEvent()
                        val multi = ev.changes.size > 1
                        if (multi || state.scale > 1.001f) {
                            val zoom = ev.calculateZoom(); val pan = ev.calculatePan(); val c = ev.calculateCentroid()
                            if (zoom != 1f || pan != Offset.Zero) {
                                val center = Offset(state.box.width / 2f, state.box.height / 2f)
                                state.zoomBy(zoom, c - center, pan)
                                ev.changes.forEach { if (it.positionChanged()) it.consume() }
                            }
                        }
                    } while (ev.changes.any { it.pressed })
                }
            }
            .pointerInput(Unit) {
                detectTapGestures(
                    onDoubleTap = { p ->
                        val center = Offset(state.box.width / 2f, state.box.height / 2f)
                        if (state.scale > 1.5f) state.reset() else state.zoomBy(3.5f / state.scale, p - center)
                    },
                    onTap = { p ->
                        val cb = tapCb.value ?: return@detectTapGestures
                        // quy đổi về toạ độ ảnh: bỏ zoom/di chuyển, rồi bỏ viền do ContentScale.Fit
                        val w = state.box.width.toFloat(); val h = state.box.height.toFloat()
                        val cx = w / 2f; val cy = h / 2f
                        val ux = (p.x - cx - state.offset.x) / state.scale + cx
                        val uy = (p.y - cy - state.offset.y) / state.scale + cy
                        cb(ux / w, uy / h)    // toạ độ trong khung (chưa trừ viền Fit) — ObjectScreen tự quy đổi
                    },
                )
            },
    ) {
        Image(
            bitmap, null, contentScale = ContentScale.Fit, filterQuality = FilterQuality.High,
            modifier = Modifier.fillMaxSize().graphicsLayer {
                scaleX = state.scale; scaleY = state.scale
                translationX = state.offset.x; translationY = state.offset.y
            },
        )
        Box(Modifier.fillMaxSize().graphicsLayer {
            scaleX = state.scale; scaleY = state.scale
            translationX = state.offset.x; translationY = state.offset.y
        }) { overlay() }
    }
}
