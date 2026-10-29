package com.hung.vibefood.ui

import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.InputChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.vibefood.data.Categories
import com.hung.vibefood.geofence.Geofences
import com.hung.vibefood.location.LatLng
import com.hung.vibefood.util.Geo
import kotlinx.coroutines.launch

@Composable
private fun Section(title: String) {
    Spacer(Modifier.height(12.dp))
    Text(title, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = C.Text)
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SettingsScreen(vm: MainViewModel) {
    val s by vm.settings.collectAsStateWithLifecycle()
    val googleCount by vm.googleCount.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var newCat by remember { mutableStateOf("") }
    var showPrescan by remember { mutableStateOf(false) }

    // Geofencing cần quyền vị trí nền (Android 10+) và quyền thông báo (Android 13+)
    val bgLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        vm.setGeofence(Geofences.canRun(context))
        if (!Geofences.canRun(context)) vm.toast("Cần chọn \"Luôn cho phép\" vị trí để nhận thông báo")
    }
    val notifLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        if (Build.VERSION.SDK_INT >= 29) bgLauncher.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        else vm.setGeofence(true)
    }

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text("Cài đặt", fontSize = 26.sp, fontWeight = FontWeight.Bold, color = C.Text)

        Section("Nguồn dữ liệu")
        Text(
            "Mỗi lần quét gọi song song mọi nguồn đang bật rồi gộp, bỏ trùng. Nguồn nào chưa có key thì bỏ qua.",
            fontSize = 12.sp, color = C.Sub,
        )
        SourceRow("OpenStreetMap", "Miễn phí, không cần key. Không có rating.", null, null, s.osmEnabled,
            onToggle = { on -> vm.updateSettings { it.copy(osmEnabled = on) } })
        SourceRow("Geoapify", "3.000 credit/ngày, không cần thẻ.", s.geoapifyKey, "https://myprojects.geoapify.com/",
            onKey = { k -> vm.updateSettings { it.copy(geoapifyKey = k) } })
        SourceRow("Foursquare", "Có hạn mức miễn phí (Pro endpoints).", s.foursquareKey, "https://foursquare.com/developers/home",
            onKey = { k -> vm.updateSettings { it.copy(foursquareKey = k) } })
        SourceRow("Apify · Google Maps", "Có rating + số đánh giá. ~\$0,004/quán, free \$5/tháng. Chậm 30–90 giây.",
            s.apifyToken, "https://console.apify.com/settings/integrations", s.apifyEnabled,
            onKey = { k -> vm.updateSettings { it.copy(apifyToken = k) } },
            onToggle = { on -> vm.updateSettings { it.copy(apifyEnabled = on) } })

        Section("Ngưỡng lọc theo rating")
        Text("Rating tối thiểu: ${"%.1f".format(s.minRating)}", color = C.Sub2)
        Slider(
            value = s.minRating.toFloat(), valueRange = 0f..5f, steps = 49,
            onValueChange = { v -> vm.updateSettings { it.copy(minRating = Math.round(v * 10) / 10.0) } },
        )
        Text("Số đánh giá tối thiểu: ${s.minReviews}", color = C.Sub2)
        Slider(
            value = s.minReviews.toFloat(), valueRange = 0f..1000f,
            onValueChange = { v -> vm.updateSettings { it.copy(minReviews = (v / 10).toInt() * 10) } },
        )
        Text("Chỉ áp dụng cho quán có rating (từ Apify). Quán chưa có rating, quán tự thêm và quán yêu thích luôn hiện.", fontSize = 12.sp, color = C.Sub)

        Section("Giới hạn lượt quét mỗi ngày")
        NumberField(s.dailyLimit, "Lượt / ngày") { n -> vm.updateSettings { it.copy(dailyLimit = n.coerceAtLeast(1)) } }

        Section("Danh sách loại món")
        Text("Quán ăn, Cafe, Tiệm bánh tìm theo loại; các món khác tìm theo tên quán.", fontSize = 12.sp, color = C.Sub)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            s.categories.forEach { c ->
                InputChip(
                    selected = false,
                    onClick = { vm.updateSettings { st -> st.copy(categories = st.categories - c) } },
                    label = { Text(c) },
                    trailingIcon = { Text("✕", color = C.Sub) },
                )
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(newCat, { newCat = it }, label = { Text("Thêm món (vd: Hủ tiếu)") }, singleLine = true, modifier = Modifier.weight(1f))
            TextButton(onClick = {
                val c = newCat.trim()
                if (c.isNotEmpty() && c !in s.categories && c != Categories.ALL) vm.updateSettings { it.copy(categories = it.categories + c) }
                newCat = ""
            }) { Text("Thêm") }
        }

        Section("Quét sẵn khu vực")
        Text("Quét theo lưới điểm cách nhau 500 m khi đang có Wi‑Fi, để dùng offline sau.", fontSize = 12.sp, color = C.Sub)
        OutlinedButton(onClick = { vm.resetPrescan(); showPrescan = true }) { Text("Quét sẵn khu vực…", color = C.Text) }

        Section("Gemini")
        var askAuto by remember { mutableStateOf(false) }
        AutoPasteRow(onNeedManual = { askAuto = true })
        if (askAuto) AutoPasteDialog { askAuto = false }

        Section("Thông báo gần quán của tôi")
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Báo khi vào bán kính 200 m của quán tự thêm (tối đa 100 quán, chạy cả khi offline)",
                fontSize = 13.sp, color = C.Sub2, modifier = Modifier.weight(1f))
            Switch(checked = s.geofenceEnabled, onCheckedChange = { on ->
                when {
                    !on -> vm.setGeofence(false)
                    Build.VERSION.SDK_INT >= 33 -> notifLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                    Build.VERSION.SDK_INT >= 29 -> bgLauncher.launch(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                    else -> vm.setGeofence(true)
                }
            })
        }

        Section("Dữ liệu")
        Text("Đang lưu $googleCount quán lấy từ API trong máy.", color = C.Sub2)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Tự xóa quán API không cập nhật quá N ngày (0 = tắt; giữ quán yêu thích)", fontSize = 13.sp, color = C.Sub2, modifier = Modifier.weight(1f))
        }
        NumberField(s.cleanupDays, "Số ngày") { n ->
            vm.updateSettings { it.copy(cleanupDays = n.coerceAtLeast(0)) }
        }
        if (s.cleanupDays > 0) TextButton(onClick = { vm.cleanupNow() }) { Text("Dọn ngay") }
        ExportSection(vm)
        Spacer(Modifier.height(24.dp))
    }

    if (showPrescan) PrescanDialog(vm) { showPrescan = false }
}

@Composable
private fun NumberField(value: Int, label: String, onChange: (Int) -> Unit) {
    var text by remember(value) { mutableStateOf(value.toString()) }
    OutlinedTextField(
        text, { t -> text = t.filter(Char::isDigit).take(4); text.toIntOrNull()?.let(onChange) },
        label = { Text(label) }, singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
        modifier = Modifier.fillMaxWidth(),
    )
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun PrescanDialog(vm: MainViewModel, onDismiss: () -> Unit) {
    val s by vm.settings.collectAsStateWithLifecycle()
    val ui by vm.ui.collectAsStateWithLifecycle()
    val state by vm.prescan.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    var useCurrent by remember { mutableStateOf(true) }
    var address by remember { mutableStateOf("") }
    var center by remember { mutableStateOf<LatLng?>(null) }
    var centerLabel by remember { mutableStateOf<String?>(null) }
    var area by remember { mutableFloatStateOf(1000f) }
    var picked by remember { mutableStateOf(setOf("Quán ăn", "Cafe")) }
    var confirm by remember { mutableStateOf(false) }

    val c = if (useCurrent) ui.location else center
    val requests = c?.let { vm.prescanPoints(it, area.toInt()).size * picked.size } ?: 0

    AlertDialog(
        onDismissRequest = { if (!state.running) onDismiss() },
        containerColor = C.Bg,
        title = { Text("Quét sẵn khu vực") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                if (state.running || state.done > 0 || state.error != null) {
                    LinearProgressIndicator(
                        progress = { if (state.total == 0) 0f else state.done / state.total.toFloat() },
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Text("${state.done}/${state.total} request · ${state.newPlaces} quán mới", color = C.Sub2)
                    state.error?.let { Text(it, color = C.Accent) }
                    if (!state.running && state.error == null) Text("Đã xong.", fontWeight = FontWeight.Bold)
                    return@Column
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(useCurrent, { useCurrent = true }); Text("Vị trí hiện tại")
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(!useCurrent, { useCurrent = false }); Text("Địa chỉ khác")
                }
                if (!useCurrent) {
                    OutlinedTextField(address, { address = it; center = null; centerLabel = null }, label = { Text("Địa chỉ trung tâm") }, modifier = Modifier.fillMaxWidth())
                    TextButton(onClick = {
                        scope.launch {
                            val r = vm.geocode(address)
                            center = r?.let { LatLng(it.lat, it.lng) }
                            centerLabel = r?.address ?: "Không tìm thấy địa chỉ"
                        }
                    }, enabled = address.isNotBlank()) { Text("Tìm") }
                    centerLabel?.let { Text(it, fontSize = 12.sp, color = C.Sub) }
                }
                Text("Phạm vi: ${Geo.formatDistance(area.toDouble())}", color = C.Sub2)
                Slider(area, { area = (it / 100).toInt() * 100f }, valueRange = 500f..3000f)
                Text("Loại cần quét", color = C.Sub2)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    s.categories.forEach { cat ->
                        FilterChip(
                            selected = cat in picked,
                            onClick = { picked = if (cat in picked) picked - cat else picked + cat },
                            label = { Text(cat) },
                        )
                    }
                }
                HorizontalDivider()
                Text("Ước tính: $requests request", fontWeight = FontWeight.Bold, color = C.Accent)
                Text("Mỗi request gọi mọi nguồn đang bật; Apify tính tiền theo số quán.", fontSize = 12.sp, color = C.Sub)
            }
        },
        confirmButton = {
            when {
                state.running -> TextButton(onClick = vm::stopPrescan) { Text("Dừng", color = C.Accent) }
                state.done > 0 || state.error != null -> TextButton(onClick = onDismiss) { Text("Đóng") }
                else -> TextButton(onClick = { confirm = true }, enabled = c != null && requests > 0) { Text("Bắt đầu") }
            }
        },
        dismissButton = { if (!state.running) TextButton(onClick = onDismiss) { Text("Hủy") } },
    )

    if (confirm) AlertDialog(
        onDismissRequest = { confirm = false },
        title = { Text("Gọi $requests request?") },
        text = { Text("Mỗi request gọi mọi nguồn đang bật và tính vào hạn mức của từng nguồn. Có thể dừng giữa chừng.") },
        confirmButton = {
            TextButton(onClick = {
                confirm = false
                c?.let { vm.startPrescan(it, area.toInt(), s.categories.filter { cat -> cat in picked }) }
            }) { Text("Xác nhận") }
        },
        dismissButton = { TextButton(onClick = { confirm = false }) { Text("Hủy") } },
    )
}

@Composable
private fun SourceRow(
    title: String, info: String, key: String?, keyUrl: String?, enabled: Boolean? = null,
    onKey: (String) -> Unit = {}, onToggle: (Boolean) -> Unit = {},
) {
    val context = LocalContext.current
    var text by remember(key) { mutableStateOf(key.orEmpty()) }
    var show by remember { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(title, fontWeight = FontWeight.SemiBold, color = C.Text)
                Text(info, fontSize = 12.sp, color = C.Sub)
            }
            when {
                enabled != null -> Switch(checked = enabled, onCheckedChange = onToggle)
                key.isNullOrBlank() -> Text("chưa có key", fontSize = 12.sp, color = C.Sub)
                else -> Text("đang bật", fontSize = 12.sp, color = C.NewFg, fontWeight = FontWeight.Bold)
            }
        }
        if (key != null) {
            OutlinedTextField(
                text, { text = it.trim() }, label = { Text("Key / token") }, singleLine = true,
                visualTransformation = if (show) VisualTransformation.None else PasswordVisualTransformation(),
                modifier = Modifier.fillMaxWidth(),
            )
            Row(verticalAlignment = Alignment.CenterVertically) {
                keyUrl?.let { url ->
                    TextButton(onClick = {
                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
                    }) { Text("Lấy key") }
                }
                TextButton(onClick = { show = !show }) { Text(if (show) "Ẩn" else "Hiện") }
                Spacer(Modifier.weight(1f))
                TextButton(onClick = { onKey(text) }, enabled = text != key) { Text("Lưu", fontWeight = FontWeight.Bold) }
            }
        }
        HorizontalDivider(color = C.CardBorder)
    }
}

/** Xuất database ra JSON / bảng để dán sang máy khác (Quán của tôi → Nhập từ text). */
@Composable
private fun ExportSection(vm: MainViewModel) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var withApi by remember { mutableStateOf(false) }

    fun export(json: Boolean) = scope.launch {
        val (text, n) = vm.exportText(json, withApi)
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        runCatching { cm.setPrimaryClip(ClipData.newPlainText("VibeFood export", text)) }
        val send = Intent(Intent.ACTION_SEND).setType("text/plain")
            .putExtra(Intent.EXTRA_SUBJECT, "Quán Ngon – $n quán")
            .putExtra(Intent.EXTRA_TEXT, text)
        runCatching { context.startActivity(Intent.createChooser(send, "Gửi $n quán").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
        vm.toast("Đã chép $n quán vào bộ nhớ tạm")
    }

    Section("Xuất dữ liệu")
    Text("Chép vào bộ nhớ tạm và mở bảng chia sẻ (Zalo, Gmail, Drive…). Bên máy kia: Quán của tôi → Nhập từ text → Dán.",
        fontSize = 12.sp, color = C.Sub)
    Row(verticalAlignment = Alignment.CenterVertically) {
        androidx.compose.material3.Checkbox(withApi, { withApi = it })
        Text("Kèm quán lấy từ API (mặc định chỉ quán tự thêm)", fontSize = 13.sp, color = C.Sub2)
    }
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedButton(onClick = { export(true) }, modifier = Modifier.weight(1f)) { Text("Xuất JSON", color = C.Text) }
        OutlinedButton(onClick = { export(false) }, modifier = Modifier.weight(1f)) { Text("Xuất bảng (text)", color = C.Text) }
    }
}
