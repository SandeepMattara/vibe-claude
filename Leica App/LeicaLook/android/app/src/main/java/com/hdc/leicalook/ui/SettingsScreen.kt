package com.hdc.leicalook.ui

import android.app.Activity
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.hdc.leicalook.ads.Ads
import com.hdc.leicalook.engine.DateMode
import com.hdc.leicalook.engine.ExifMode
import com.hdc.leicalook.engine.OutFormat

@Composable
fun SettingsScreen(vm: AppViewModel, onBackup: () -> Unit, onRestore: () -> Unit, onClose: () -> Unit) {
    BackHandler(onBack = onClose)
    var format by remember { mutableStateOf(vm.prefs.format) }
    var exif by remember { mutableStateOf(vm.prefs.exif) }
    var dateMode by remember { mutableStateOf(vm.prefs.dateMode) }
    val activity = LocalContext.current as? Activity
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).statusBarsPadding()) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(L("Cài đặt"), style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f).padding(start = 8.dp))
            TextButton(onClick = onClose) { Text(L("Xong"), color = LeicaRed) }
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Section("Ngôn ngữ") {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(selected = Lang.code == "vi", onClick = { vm.setLang("vi") }, label = { Text("Tiếng Việt") })
                    FilterChip(selected = Lang.code == "en", onClick = { vm.setLang("en") }, label = { Text("English") })
                }
            }
            com.hdc.leicalook.ads.NativeAdCard(100)      // 1 quảng cáo native giữa section đầu và section thứ hai
            Section("Định dạng ảnh lưu ra") {
                OutFormat.entries.forEach { f ->
                    Row(Modifier.fillMaxWidth().clickable { format = f; vm.prefs.format = f }, verticalAlignment = Alignment.CenterVertically) {
                        RadioButton(format == f, { format = f; vm.prefs.format = f }); Text(L(f.label))
                    }
                }
                Note("Ảnh luôn được xử lý ở độ phân giải gốc, không resize, không làm mờ.")
            }
            Section("Siêu dữ liệu (EXIF / GPS)") {
                ExifMode.entries.forEach { m ->
                    Row(Modifier.fillMaxWidth().clickable { exif = m; vm.prefs.exif = m }, verticalAlignment = Alignment.CenterVertically) {
                        RadioButton(exif == m, { exif = m; vm.prefs.exif = m }); Text(L(m.label))
                    }
                }
                Note("Áp dụng cho ảnh JPEG lưu ra. Nên chọn xoá GPS nếu bạn định đăng ảnh lên mạng.")
            }
            Section("Ngày của ảnh sau khi lưu") {
                DateMode.entries.forEach { m ->
                    Row(Modifier.fillMaxWidth().clickable { dateMode = m; vm.prefs.dateMode = m }, verticalAlignment = Alignment.CenterVertically) {
                        RadioButton(dateMode == m, { dateMode = m; vm.prefs.dateMode = m }); Text(L(m.label))
                    }
                }
            }
            Section("Filter có sẵn") {
                Text(Lp("Đã ẩn %lld filter có sẵn.", vm.store.state.hidden.size), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                OutlinedButton(onClick = { vm.store.restoreBuiltin(); vm.message = L("Đã khôi phục filter có sẵn") }, enabled = vm.store.state.hidden.isNotEmpty()) { Text(L("Khôi phục filter đã xoá")) }
            }
            Section("Sao lưu & khôi phục") {
                OutlinedButton(onClick = onBackup, modifier = Modifier.fillMaxWidth()) { Text(L("Sao lưu filter (JSON)")) }
                OutlinedButton(onClick = onRestore, modifier = Modifier.fillMaxWidth()) { Text(L("Khôi phục từ file")) }
            }
            Section("Quyền riêng tư") {
                Text(
                    L("• Chỉnh ảnh và áp filter đều xử lý ngay trên máy.\n• Filter và cài đặt chỉ nằm trong bộ nhớ riêng của app; dùng Sao lưu để chuyển sang máy khác.\n• Ảnh của bạn không bao giờ được tải lên.\n• App có quảng cáo (Google AdMob); quảng cáo có thể dùng mã định danh quảng cáo của thiết bị theo lựa chọn của bạn."),
                    style = MaterialTheme.typography.bodySmall,
                )
                if (Ads.privacyOptionsRequired && activity != null) OutlinedButton(onClick = { Ads.showPrivacyOptions(activity) }) { Text(L("Quyền riêng tư quảng cáo")) }
            }
            Text(Lp("Leica Look 1.0 · %lld filter có sẵn · %lld nhóm", vm.store.builtin.size, com.hdc.leicalook.model.Groups.builtin.size), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun Note(vi: String) = Text(L(vi), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(L(title), style = MaterialTheme.typography.titleSmall, color = LeicaRed)
        content()
        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant, modifier = Modifier.padding(top = 6.dp))
    }
}
