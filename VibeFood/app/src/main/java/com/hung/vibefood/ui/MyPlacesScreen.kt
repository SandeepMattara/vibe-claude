package com.hung.vibefood.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material3.Icon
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.vibefood.data.PlaceItem
import com.hung.vibefood.util.Intents

@Composable
fun MyPlacesScreen(vm: MainViewModel) {
    val list by vm.myPlaces.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var showAdd by remember { mutableStateOf(false) }
    var showImport by remember { mutableStateOf(false) }
    val geocoding by vm.geocoding.collectAsStateWithLifecycle()
    val failed by vm.geocodeFailed.collectAsStateWithLifecycle()
    var detail by remember { mutableStateOf<PlaceItem?>(null) }
    // Chế độ "cần sửa": chỉ hiện quán chưa có tọa độ, bấm vào là mở form sửa
    var fixMode by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<com.hung.vibefood.data.ManualPlace?>(null) }
    val allItems = with(vm.repo) { list.map { (m, d) -> m.toItem(d) } }
    val byKey = list.associate { (m, _) -> m.id.toString() to m }
    val items = if (fixMode) allItems.filter { it.lat == null }.sortedBy { it.address.isNotBlank() } else allItems

    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 16.dp, bottom = 100.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Quán của tôi", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = C.Text, modifier = Modifier.weight(1f))
                    Pill("Nhập từ text", selected = false) { showImport = true }
                }
            }
            if (fixMode) item {
                InfoBox("${items.size} quán chưa có tọa độ — bấm vào quán để sửa địa chỉ", "Xong") { fixMode = false }
            } else item { Text("${items.size} quán tự thêm · gần nhất trước", fontSize = 12.sp, color = C.Sub) }
            geocoding?.let { (done, total) ->
                item { InfoBox("Đang tìm tọa độ $done/$total quán…", "Dừng") { vm.stopGeocode() } }
            }
            // Quán không có địa chỉ thì không tìm tọa độ được → tách riêng
            val noAddress = allItems.count { it.lat == null && it.address.isBlank() }
            val missing = allItems.count { it.lat == null && it.address.isNotBlank() }
            if (!fixMode && geocoding == null && missing > failed) item {
                InfoBox("${missing - failed} quán chưa có tọa độ", "Tìm tọa độ") { vm.geocodeMissing() }
            }
            if (!fixMode && noAddress > 0) item {
                InfoBox("$noAddress quán không có địa chỉ", "Sửa") { fixMode = true }
            }
            if (!fixMode && geocoding == null && failed > 0) item {
                InfoBox("$failed quán không tìm được tọa độ", "Sửa") { fixMode = true }
            }
            if (fixMode && failed > 0 && geocoding == null) item {
                InfoBox("Sửa địa chỉ xong thì quán tự được tìm lại tọa độ", "Tìm lại") { vm.geocodeMissing(retryFailed = true) }
            }
            if (items.isEmpty()) item {
                Text("Chưa có quán nào. Bấm + để thêm quán bạn biết mà các nguồn không có.", color = C.Sub, modifier = Modifier.padding(vertical = 24.dp))
            }
            items(items, key = { it.key }) { p ->
                PlaceCard(
                    p, onClick = { if (fixMode) editing = byKey[p.key] else Intents.openPlace(context, p) }, onLongClick = { detail = p },
                    onAskGemini = { if (!askGemini(context, vm, vm.placeReviewPrompt(p))) vm.toast("Không mở được Gemini nổi — câu hỏi đã được chép") },
                )
            }
        }
        Box(
            Modifier.align(Alignment.BottomEnd).padding(end = 20.dp, bottom = 20.dp)
                .size(56.dp).clip(CircleShape).background(C.Text).clickable { showAdd = true },
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Filled.Add, "Thêm quán", tint = Color.White) }
    }
    if (showAdd) ManualPlaceDialog(vm, null) { showAdd = false }
    if (showImport) ImportDialog(vm) { showImport = false }
    editing?.let { ManualPlaceDialog(vm, it) { editing = null } }
    detail?.let { PlaceDetailSheet(vm, it) { detail = null } }
}
