package com.hung.vibefood.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Slider
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.vibefood.data.Categories
import com.hung.vibefood.data.PlaceItem
import com.hung.vibefood.util.Geo
import com.hung.vibefood.util.Intents

@Composable
fun NearbyScreen(vm: MainViewModel, ui: UiState, onRequestLocation: () -> Unit) {
    val settings by vm.settings.collectAsStateWithLifecycle()
    val today by vm.todayCount.collectAsStateWithLifecycle()
    val latest by vm.latestScan.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val snackbar = remember { SnackbarHostState() }
    var showRadius by remember { mutableStateOf(false) }
    var showAdd by remember { mutableStateOf(false) }
    var showGemini by remember { mutableStateOf(false) }
    var detail by remember { mutableStateOf<PlaceItem?>(null) }

    LaunchedEffect(ui.message) {
        ui.message?.let { snackbar.showSnackbar(it); vm.consumeMessage() }
    }

    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 220.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Quanh đây", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = C.Text, modifier = Modifier.weight(1f))
                    Pill("Bán kính ${Geo.formatDistance(settings.radiusM.toDouble())}", selected = false) { showRadius = true }
                }
            }
            if (ui.offline) item { OfflineBanner() }
            if (ui.locationDenied) item {
                InfoBox("Chưa có quyền vị trí — app chỉ hiện quán tự thêm.", "Cấp quyền", onRequestLocation)
            }
            item {
                Button(
                    onClick = { vm.scan() },
                    enabled = !ui.scanning,
                    modifier = Modifier.fillMaxWidth().height(52.dp),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = C.Accent, disabledContainerColor = C.Accent.copy(alpha = 0.6f)),
                ) {
                    if (ui.scanning || ui.locating) CircularProgressIndicator(Modifier.size(20.dp), color = Color.White, strokeWidth = 2.dp)
                    else Icon(Icons.Filled.Search, null, tint = Color.White)
                    Spacer(Modifier.width(8.dp))
                    Text(if (ui.scanning) "Đang quét…" else "Quét quán quanh đây", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White)
                }
                Spacer(Modifier.height(6.dp))
                Row {
                    Text("Hôm nay đã quét $today/${settings.dailyLimit} lượt", fontSize = 12.sp, color = C.Sub, modifier = Modifier.weight(1f))
                    Text("Gần nhất: ${minutesAgo(latest)}", fontSize = 12.sp, color = C.Sub)
                }
            }
            item {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    items(listOf(Categories.ALL) + settings.categories) { c ->
                        Pill(c, selected = c == ui.chip) { vm.selectChip(c) }
                    }
                }
            }
            // Lọc theo nguồn + số quán mỗi nguồn, để xem nguồn nào cho kết quả tốt
            val counts = ui.allItems.flatMap { it.sourceLabel.split(" · ") }.groupingBy { it }.eachCount()
            if (counts.size > 1 || ui.sourceFilter != null) item {
                LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    item { SmallPill("Mọi nguồn (${ui.allItems.size})", ui.sourceFilter == null) { vm.selectSource(null) } }
                    items(counts.entries.sortedByDescending { it.value }.toList()) { (src, n) ->
                        SmallPill("$src ($n)", ui.sourceFilter == src) { vm.selectSource(src) }
                    }
                }
            }
            if (ui.items.isEmpty()) item {
                Text(
                    if (ui.location == null) "Đang chờ vị trí…" else "Chưa có quán nào phù hợp. Thử quét, tăng bán kính hoặc hạ ngưỡng rating trong Cài đặt.",
                    color = C.Sub, fontSize = 14.sp, modifier = Modifier.padding(vertical = 24.dp),
                )
            }
            items(ui.items, key = { "${it.source}-${it.key}" }) { p ->
                PlaceCard(
                    p, onClick = { Intents.openPlace(context, p) }, onLongClick = { detail = p },
                    onAskGemini = { if (!askGemini(context, vm, vm.placeReviewPrompt(p))) vm.toast("Không mở được Gemini nổi — câu hỏi đã được chép") },
                )
            }
            if (ui.items.isNotEmpty()) item {
                Text("Bấm để mở Google Maps · Nhấn giữ để xem chi tiết, chỉ đường", fontSize = 12.sp, color = C.Sub, modifier = Modifier.padding(top = 4.dp))
            }
        }

        // Nút Gemini nổi, ngay trên nút "+"
        Box(
            Modifier.align(Alignment.BottomEnd).padding(end = 20.dp, bottom = 20.dp + 56.dp + 12.dp)
                .size(56.dp).clip(CircleShape).background(C.Accent).clickable { showGemini = true },
            contentAlignment = Alignment.Center,
        ) { Text("✦", color = Color.White, fontSize = 24.sp) }

        Box(
            Modifier.align(Alignment.BottomEnd).padding(end = 20.dp, bottom = 20.dp) // 92dp tính từ đáy màn hình, gồm thanh tab 72dp
                .size(56.dp).clip(CircleShape).background(C.Text).clickable { showAdd = true },
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Filled.Add, "Thêm quán", tint = Color.White) }

        SnackbarHost(snackbar, Modifier.align(Alignment.BottomCenter).padding(bottom = 8.dp))
    }

    if (showRadius) RadiusDialog(settings.radiusM, onDismiss = { showRadius = false }) { r ->
        vm.updateSettings { it.copy(radiusM = r) }
        showRadius = false
    }
    if (showAdd) ManualPlaceDialog(vm, initial = null, defaultCategory = ui.chip.takeIf { it != Categories.ALL }) { showAdd = false }
    detail?.let { PlaceDetailSheet(vm, it) { detail = null } }
    if (showGemini) GeminiPopup(vm) { showGemini = false }
}

@Composable
fun Pill(text: String, selected: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(22.dp)
    Box(
        Modifier.height(44.dp).clip(shape)
            .background(if (selected) C.Text else C.Card)
            .then(if (selected) Modifier else Modifier.border(1.dp, C.ChipBorder, shape))
            .clickable(onClick = onClick).padding(horizontal = 16.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 14.sp, color = if (selected) C.Bg else C.Text, fontWeight = FontWeight.Medium)
    }
}

@Composable
fun SmallPill(text: String, selected: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(16.dp)
    Box(
        Modifier.height(32.dp).clip(shape)
            .background(if (selected) C.GoogleFg else C.Card)
            .then(if (selected) Modifier else Modifier.border(1.dp, C.ChipBorder, shape))
            .clickable(onClick = onClick).padding(horizontal = 12.dp),
        contentAlignment = Alignment.Center,
    ) { Text(text, fontSize = 12.sp, color = if (selected) Color.White else C.Sub2, fontWeight = FontWeight.Medium) }
}

@Composable
private fun OfflineBanner() {
    Text(
        "Dữ liệu offline — đang hiện quán đã lưu trong máy",
        color = C.OfflineFg, fontSize = 13.sp, fontWeight = FontWeight.Medium,
        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(C.OfflineBg).padding(horizontal = 14.dp, vertical = 10.dp),
    )
}

@Composable
fun InfoBox(text: String, action: String, onAction: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(C.ManualBg).padding(start = 14.dp, end = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(text, color = C.ManualFg, fontSize = 13.sp, modifier = Modifier.weight(1f))
        TextButton(onClick = onAction) { Text(action, color = C.Accent, fontWeight = FontWeight.Bold) }
    }
}

@Composable
private fun RadiusDialog(current: Int, onDismiss: () -> Unit, onPick: (Int) -> Unit) {
    var v by remember { mutableFloatStateOf(current.toFloat()) }
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = C.Bg,
        title = { Text("Bán kính tìm quán") },
        text = {
            Column {
                Text(Geo.formatDistance(v.toDouble()), fontSize = 22.sp, fontWeight = FontWeight.Bold, color = C.Accent)
                Slider(value = v, onValueChange = { v = (it / 100).toInt() * 100f }, valueRange = 500f..5000f)
                Text("Từ 500 m đến 5 km", fontSize = 12.sp, color = C.Sub)
            }
        },
        confirmButton = { TextButton(onClick = { onPick(v.toInt()) }) { Text("Chọn") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Hủy") } },
    )
}
