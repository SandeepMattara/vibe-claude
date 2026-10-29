package com.leicalook.app.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leicalook.app.toon.ToonStyle
import kotlinx.coroutines.delay
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.getValue

/** Chuyển ảnh thành tranh/hoạt hình: 10 phong cách, giữ ảnh gốc, lưu ở độ phân giải đầy đủ. */
@Composable
fun ToonScreen(vm: AppViewModel) {
    BackHandler { vm.closeToon() }
    val zoom = remember { ZoomState() }
    var held by remember { mutableStateOf(false) }
    var strength by remember { mutableFloatStateOf(1f) }
    val style = vm.toonStyle
    val shown = if (held || vm.toonResult == null) vm.toonOriginal else vm.toonResult

    LaunchedEffect(strength) {            // chỉ dựng lại khi người dùng dừng kéo thanh trượt
        delay(250)
        if (kotlin.math.abs(strength - vm.toonStrength) > 0.001f) vm.toonSetStrength(strength)
    }

    Surface(Modifier.fillMaxSize(), color = Color(0xFF0B0B0B), contentColor = Color.White) {
        Column(Modifier.fillMaxSize().statusBarsPadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = { vm.closeToon() }) { Text("✕ Đóng", color = Color.White) }
                Text("Hoạt hình & vẽ tay", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                TextButton(onClick = { vm.saveToon() }, enabled = style != null && vm.toonResult != null && vm.toonSaving == null && vm.toonBusy == null) {
                    Text("Lưu ảnh", color = LeicaRed, fontWeight = FontWeight.Bold)
                }
            }

            Box(Modifier.weight(1f).fillMaxWidth().background(Color.Black), contentAlignment = Alignment.Center) {
                val img = shown
                if (img != null) {
                    ZoomableImage(img, zoom)
                    Text(
                        if (held || style == null) "ẢNH GỐC" else style.label.uppercase(), color = Color.White, fontSize = 12.sp,
                        modifier = Modifier.align(Alignment.TopStart).padding(10.dp).clip(RoundedCornerShape(50)).background(Color(0x99000000)).padding(horizontal = 10.dp, vertical = 5.dp),
                    )
                    if (vm.toonResult != null) Text(
                        "Giữ để xem ảnh gốc", color = Color.White, fontSize = 13.sp,
                        modifier = Modifier.align(Alignment.BottomEnd).padding(10.dp).clip(RoundedCornerShape(50)).background(Color(0xCC000000))
                            .border(1.dp, Color(0x55FFFFFF), RoundedCornerShape(50))
                            .pointerInput(Unit) { detectTapGestures(onPress = { held = true; tryAwaitRelease(); held = false }) }
                            .padding(horizontal = 14.dp, vertical = 8.dp),
                    )
                }
                vm.toonBusy?.let {
                    Column(Modifier.align(Alignment.Center).clip(RoundedCornerShape(14.dp)).background(Color(0xDD000000)).padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        CircularProgressIndicator(color = LeicaRed); Text(it, fontSize = 13.sp)
                    }
                }
                vm.toonInstall?.let { p ->
                    Column(Modifier.align(Alignment.Center).clip(RoundedCornerShape(14.dp)).background(Color(0xEE000000)).padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("Đang cài các model AI (chỉ lần đầu)", fontSize = 13.sp)
                        LinearProgressIndicator(progress = { p }, color = LeicaRed, modifier = Modifier.fillMaxWidth(0.7f))
                    }
                }
                vm.toonSaving?.let { p ->
                    Column(Modifier.align(Alignment.Center).clip(RoundedCornerShape(14.dp)).background(Color(0xEE000000)).padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("Đang dựng và lưu ở độ phân giải gốc…", fontSize = 13.sp)
                        LinearProgressIndicator(progress = { p }, color = LeicaRed, modifier = Modifier.fillMaxWidth(0.7f))
                    }
                }
            }

            Column(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surface).navigationBarsPadding().padding(bottom = 8.dp)) {
                LazyRow(contentPadding = PaddingValues(horizontal = 10.dp, vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(ToonStyle.entries.toList()) { s ->
                        FilterChip(style == s, { if (vm.toonBusy == null && vm.toonSaving == null && vm.toonOriginal != null) vm.toonPick(s) },
                            enabled = vm.toonOriginal != null, label = { Text(s.label) })
                    }
                }
                Text(
                    style?.hint ?: "Chọn một phong cách. Ảnh gốc luôn được giữ nguyên; khi lưu, ảnh được dựng lại ở độ phân giải đầy đủ.",
                    fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(horizontal = 14.dp),
                )
                if (style != null) Column(Modifier.padding(horizontal = 14.dp, vertical = 4.dp)) {
                    LabeledSlider("Mức độ", (strength * 100).toInt(), 0..100, display = { "$it%" }) { strength = it / 100f }
                }
            }
        }
    }
}
