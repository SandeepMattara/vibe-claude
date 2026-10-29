package com.leicalook.app.ui

import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.unit.dp
import com.leicalook.app.engine.ExifMode
import com.leicalook.app.engine.OutFormat
import com.leicalook.app.model.FilterItem
import com.leicalook.app.model.Groups
import kotlin.math.roundToInt

@Composable
fun BatchScreen(vm: AppViewModel, initial: FilterItem?, onClose: () -> Unit) {
    BackHandler { if (vm.batch?.finished != false) { vm.closeBatch(); onClose() } }
    var uris by remember { mutableStateOf<List<Uri>>(emptyList()) }
    var chosen by remember { mutableStateOf(initial) }
    var intensity by remember { mutableStateOf(1f) }
    var group by remember { mutableStateOf(initial?.group ?: "Leica") }
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(100)) { if (it.isNotEmpty()) uris = it }
    val st = vm.batch

    androidx.compose.material3.Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background, contentColor = MaterialTheme.colorScheme.onBackground) {
    Column(Modifier.fillMaxSize().statusBarsPadding().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Xử lý hàng loạt", style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
            TextButton(onClick = { vm.closeBatch(); onClose() }, enabled = st?.finished != false) { Text("Đóng") }
        }
        if (st == null) {
            Text("Mỗi ảnh được áp cùng một filter ở độ phân giải gốc và lưu thành bản sao mới; ảnh gốc không bị đổi.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            OutlinedButton(onClick = { pick.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }) {
                Text(if (uris.isEmpty()) "Chọn ảnh (tối đa 100)" else "Đã chọn ${uris.size} ảnh — chọn lại")
            }
            Text("Filter", style = MaterialTheme.typography.titleSmall)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                items(vm.store.groupsWithItems()) { g -> FilterChip(selected = group == g, onClick = { group = g }, label = { Text(g) }) }
            }
            LazyColumn(Modifier.weight(1f)) {
                items(vm.store.forGroup(group), key = { it.id }) { f ->
                    Row(Modifier.fillMaxWidth().clickable { chosen = f }.padding(vertical = 2.dp), verticalAlignment = Alignment.CenterVertically) {
                        RadioButton(selected = chosen?.id == f.id, onClick = { chosen = f })
                        Text(f.name)
                    }
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Cường độ ${(intensity * 100).roundToInt()}%", modifier = Modifier.padding(end = 12.dp))
                Slider(intensity, { intensity = it }, modifier = Modifier.weight(1f), colors = SliderDefaults.colors(thumbColor = LeicaRed, activeTrackColor = LeicaRed))
            }
            Button(onClick = { chosen?.let { vm.runBatch(uris, it, intensity) } }, enabled = uris.isNotEmpty() && chosen != null, modifier = Modifier.fillMaxWidth()) {
                Text("Bắt đầu${chosen?.let { " với “${it.name}”" } ?: ""}")
            }
        } else {
            Text(if (st.finished) "Hoàn tất" else "Đang xử lý: ${st.current}", style = MaterialTheme.typography.titleMedium)
            LinearProgressIndicator(progress = { st.done.toFloat() / st.total }, modifier = Modifier.fillMaxWidth(), color = LeicaRed)
            Text("${st.done}/${st.total} ảnh · lưu tại Pictures/LeicaLook", style = MaterialTheme.typography.bodySmall)
            if (st.finished) {
                Text(if (st.failures.isEmpty()) "Tất cả ảnh đã được lưu." else "${st.failures.size} ảnh lỗi:", style = MaterialTheme.typography.bodyMedium)
                val ctx2 = androidx.compose.ui.platform.LocalContext.current
                st.lastUri?.let { u ->
                    OutlinedButton(onClick = {
                        runCatching { ctx2.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW).setDataAndType(u, "image/*").addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION or android.content.Intent.FLAG_ACTIVITY_NEW_TASK)) }
                    }) { Text("Xem ảnh vừa lưu (album LeicaLook)") }
                }
                LazyColumn { items(st.failures) { Text(it, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error) } }
            }
        }
    }
    }
}

@Composable
fun SettingsScreen(vm: AppViewModel, onGuide: (Int) -> Unit = {}) {
    var format by remember { mutableStateOf(vm.prefs.format) }
    var exif by remember { mutableStateOf(vm.prefs.exif) }
    var dateMode by remember { mutableStateOf(vm.prefs.dateMode) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text("Cài đặt", style = MaterialTheme.typography.titleLarge)

        Section("Hướng dẫn") {
            GUIDES.forEachIndexed { i, g ->
                Row(Modifier.fillMaxWidth().clickable { onGuide(i) }.padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(g.title, style = MaterialTheme.typography.bodyLarge)
                        Text(g.subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Text("›", color = LeicaRed, style = MaterialTheme.typography.titleLarge)
                }
            }
        }

        Section("Định dạng ảnh lưu ra") {
            OutFormat.entries.forEach { f ->
                Row(Modifier.fillMaxWidth().clickable { format = f; vm.prefs.format = f }, verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(format == f, { format = f; vm.prefs.format = f }); Text(f.label)
                }
            }
            Text("Ảnh luôn được xử lý ở độ phân giải gốc, không resize, không làm mờ. Ảnh đầu vào: JPEG/JPG, PNG, HEIC/HEIF, WebP, AVIF… tuỳ máy hỗ trợ.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }

        Section("Siêu dữ liệu (EXIF / GPS)") {
            ExifMode.entries.forEach { m ->
                Row(Modifier.fillMaxWidth().clickable { exif = m; vm.prefs.exif = m }, verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(exif == m, { exif = m; vm.prefs.exif = m }); Text(m.label)
                }
            }
            Text("Áp dụng cho ảnh JPEG lưu ra. Nên chọn xoá GPS nếu bạn định đăng ảnh lên mạng.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }

        Section("Ngày của ảnh sau khi lưu") {
            com.leicalook.app.engine.DateMode.entries.forEach { m ->
                Row(Modifier.fillMaxWidth().clickable { dateMode = m; vm.prefs.dateMode = m }, verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(dateMode == m, { dateMode = m; vm.prefs.dateMode = m }); Text(m.label)
                }
            }
            Text("Thư viện thường sắp ảnh theo ngày chụp. Chọn “ngày lưu” để ảnh vừa lưu luôn nằm đầu album; chọn “giữ ngày gốc” nếu muốn nó nằm cạnh ảnh gốc.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }

        Section("Filter có sẵn") {
            Text("Đã ẩn ${vm.store.state.hidden.size} filter có sẵn.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            OutlinedButton(onClick = { vm.store.restoreBuiltin(); vm.message = "Đã khôi phục filter có sẵn" }, enabled = vm.store.state.hidden.isNotEmpty()) { Text("Khôi phục filter đã xoá") }
        }

        Section("Quyền riêng tư") {
            Text(
                "• App không có quyền INTERNET nên không thể gửi dữ liệu ra ngoài.\n" +
                    "• \"Tạo ảnh AI\" chỉ chép ảnh + mô tả vào clipboard và bật Gemini nổi có sẵn trên máy khi bạn bấm; việc truyền mạng do Gemini và tài khoản Google của bạn thực hiện, không phải Leica Look.\n" +
                    "• Không API, không phân tích, không thu thập thông tin cá nhân.\n" +
                    "• Camera chỉ dùng để quét QR, hình ảnh không được lưu.\n" +
                    "• Filter và cài đặt chỉ nằm trong bộ nhớ riêng của app; dùng Sao lưu để chuyển sang máy khác.",
                style = MaterialTheme.typography.bodySmall,
            )
        }
        Text("Leica Look 1.0 · ${vm.store.builtin.size} filter có sẵn · ${Groups.builtin.size} nhóm", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(title, style = MaterialTheme.typography.titleMedium)
        content()
    }
}
