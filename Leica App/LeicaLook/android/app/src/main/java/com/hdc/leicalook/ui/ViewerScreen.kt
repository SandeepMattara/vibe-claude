package com.hdc.leicalook.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.roundToInt

/** Xem ảnh toàn màn hình ở độ phân giải cao: chụm để zoom, kéo để di chuyển, chạm đúp để phóng nhanh, giữ nút "Gốc" để so sánh. */
@Composable
fun ViewerScreen(vm: AppViewModel, onClose: () -> Unit) {
    BackHandler { vm.closeViewer(); onClose() }
    val zoom = remember { ZoomState() }
    var showOriginal by remember { mutableStateOf(false) }
    val result = vm.viewerResult
    val original = vm.viewerOriginal
    val shown = if (showOriginal) original else (result ?: original)

    Box(Modifier.fillMaxSize().background(Color.Black)) {
        if (shown != null) ZoomableImage(shown, zoom)
        else CircularProgressIndicator(Modifier.align(Alignment.Center), color = LeicaRed)

        // thanh trên
        Row(
            Modifier.fillMaxWidth().statusBarsPadding().padding(12.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Pill("✕  " + L("Đóng")) { vm.closeViewer(); onClose() }
            Text(
                (if (showOriginal) L("Ảnh gốc").uppercase() else (vm.selected?.name ?: L("Ảnh"))) + (if (!showOriginal && vm.edit != null) " *" else ""),
                color = Color.White, fontSize = 14.sp, modifier = Modifier.weight(1f), maxLines = 1,
            )
            Text("${(zoom.scale * 100).roundToInt()}%", color = Color(0xFFCCCCCC), fontSize = 13.sp)
        }

        // thanh dưới
        Column(
            Modifier.align(Alignment.BottomCenter).fillMaxWidth().navigationBarsPadding().padding(12.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            if (vm.viewerBusy) {
                Text(L("Đang xử lý ảnh độ phân giải cao…"), color = Color.White, fontSize = 12.sp)
                LinearProgressIndicator(progress = { vm.viewerProgress }, modifier = Modifier.fillMaxWidth(0.6f), color = LeicaRed)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier.clip(RoundedCornerShape(50)).background(Color(0xCC000000)).padding(horizontal = 18.dp, vertical = 10.dp)
                        .pointerInput(Unit) {
                            awaitEachGesture {
                                awaitFirstDown(); showOriginal = true
                                waitForUpOrCancellation(); showOriginal = false
                            }
                        },
                ) { Text(L("Giữ để xem Gốc"), color = Color.White, fontSize = 13.sp) }
                Pill(L("Vừa khung")) { zoom.reset() }
                Pill("100%") {
                    // 1 điểm ảnh ảnh = 1 điểm ảnh màn hình
                    val b = shown
                    if (b != null && zoom.box.width > 0) {
                        val fit = minOf(zoom.box.width.toFloat() / b.width, zoom.box.height.toFloat() / b.height)
                        zoom.scale = (1f / fit).coerceIn(1f, zoom.maxZoom); zoom.offset = androidx.compose.ui.geometry.Offset.Zero
                    }
                }
            }
            Text(L("Chụm 2 ngón để zoom · Kéo để di chuyển · Chạm đúp để phóng/thu"), color = Color(0xFFAAAAAA), fontSize = 11.sp)
        }
    }
}

@Composable
private fun Pill(text: String, onClick: () -> Unit) {
    Text(
        text, color = Color.White, fontSize = 13.sp,
        modifier = Modifier.clip(RoundedCornerShape(50)).background(Color(0xCC000000)).clickableNoRipple(onClick).padding(horizontal = 16.dp, vertical = 10.dp),
    )
}

private fun Modifier.clickableNoRipple(onClick: () -> Unit) = this.pointerInput(onClick) {
    detectTapGestures(onTap = { onClick() })
}
