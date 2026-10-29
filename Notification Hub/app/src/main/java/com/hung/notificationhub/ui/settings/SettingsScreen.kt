package com.hung.notificationhub.ui.settings

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import com.hung.notificationhub.data.HubSettings
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.hung.notificationhub.ui.hubViewModelFactory
import com.hung.notificationhub.util.SystemSettings
import kotlin.math.roundToInt

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    onBack: () -> Unit,
    onOpenApps: () -> Unit,
    onOpenBackgroundGuide: () -> Unit,
    vm: SettingsViewModel = viewModel(factory = hubViewModelFactory { SettingsViewModel(it) }),
) {
    val settings by vm.settings.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var confirmClear by remember { mutableStateOf(false) }
    // Giá trị slider tạm khi kéo; chỉ ghi DataStore khi thả tay
    var dragDays by remember { mutableStateOf<Float?>(null) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Cài đặt") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Quay lại") }
                },
            )
        },
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState())) {
            NavRow("Chọn app được gom", "${settings.allowlist.size} app đang bật", onOpenApps)
            NavRow("Quyền đọc thông báo", "Mở trang cấp quyền của hệ thống") {
                SystemSettings.openListenerSettings(context)
            }
            NavRow("Giữ app chạy nền", "Pin, tự khởi động, khoá đa nhiệm (vivo)", onOpenBackgroundGuide)
            HorizontalDivider()

            Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Bỏ qua tin OTP / mã xác thực", style = MaterialTheme.typography.bodyLarge)
                    Text("Không lưu tin có dạng mã xác thực", style = MaterialTheme.typography.bodySmall)
                }
                Switch(checked = settings.filterOtp, onCheckedChange = vm::setFilterOtp)
            }

            Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("Ẩn khỏi màn hình đa nhiệm", style = MaterialTheme.typography.bodyLarge)
                    Text(
                        "Tránh lỡ vuốt tắt / \"Dọn dẹp\" làm ngắt việc đọc thông báo. Mở lại bằng icon hoặc thông báo số tin.",
                        style = MaterialTheme.typography.bodySmall,
                    )
                }
                Switch(checked = settings.hideFromRecents, onCheckedChange = vm::setHideFromRecents)
            }

            val days = dragDays ?: settings.retentionDays.toFloat()
            Column(Modifier.padding(16.dp)) {
                Text("Tự xoá tin cũ hơn ${days.roundToInt()} ngày", style = MaterialTheme.typography.bodyLarge)
                Slider(
                    value = days,
                    onValueChange = { dragDays = it },
                    onValueChangeFinished = {
                        dragDays?.let { vm.setRetentionDays(it.roundToInt()) }
                        dragDays = null
                    },
                    valueRange = 1f..30f,
                    steps = 28,
                )
            }
            HorizontalDivider()

            AiSection(settings, vm::setAiEnabled, vm::saveGemini)
            HorizontalDivider()

            Button(
                onClick = { confirmClear = true },
                colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error),
                modifier = Modifier.fillMaxWidth().padding(16.dp),
            ) { Text("Xoá toàn bộ dữ liệu") }

            Text(
                if (settings.aiEnabled) "Dữ liệu nằm trên máy; chỉ gửi lên Gemini khi bạn bấm \"Tóm tắt bằng AI\"." else "Mọi dữ liệu chỉ nằm trên máy này, không gửi đi đâu.",
                style = MaterialTheme.typography.bodySmall,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
        }
    }

    if (confirmClear) {
        AlertDialog(
            onDismissRequest = { confirmClear = false },
            title = { Text("Xoá toàn bộ?") },
            text = { Text("Toàn bộ lịch sử thông báo đã lưu sẽ bị xoá. Danh sách app được chọn vẫn giữ.") },
            confirmButton = {
                TextButton(onClick = { vm.clearAll(); confirmClear = false }) { Text("Xoá") }
            },
            dismissButton = { TextButton(onClick = { confirmClear = false }) { Text("Huỷ") } },
        )
    }
}

@Composable
private fun NavRow(title: String, subtitle: String, onClick: () -> Unit) {
    Column(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(16.dp)) {
        Text(title, style = MaterialTheme.typography.bodyLarge)
        Text(subtitle, style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun AiSection(
    settings: HubSettings,
    onToggle: (Boolean) -> Unit,
    onSave: (String, String) -> Unit,
) {
    val context = LocalContext.current
    var apiKey by remember(settings.geminiApiKey) { mutableStateOf(settings.geminiApiKey) }
    var model by remember(settings.geminiModel) { mutableStateOf(settings.geminiModel) }
    val dirty = apiKey.trim() != settings.geminiApiKey || model.trim() != settings.geminiModel

    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("Tóm tắt bằng Gemini (cloud)", style = MaterialTheme.typography.bodyLarge)
                Text(
                    "Nội dung tin sẽ được gửi tới Google khi bấm tóm tắt. Máy này không có Gemini Nano nên không tóm tắt offline được.",
                    style = MaterialTheme.typography.bodySmall,
                )
            }
            Switch(checked = settings.aiEnabled, onCheckedChange = onToggle)
        }
        if (settings.aiEnabled) {
            OutlinedTextField(
                value = apiKey,
                onValueChange = { apiKey = it },
                label = { Text("Gemini API key") },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                modifier = Modifier.fillMaxWidth(),
            )
            OutlinedTextField(
                value = model,
                onValueChange = { model = it },
                label = { Text("Model") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { onSave(apiKey, model) }, enabled = dirty) { Text("Lưu") }
                OutlinedButton(onClick = {
                    runCatching {
                        context.startActivity(
                            Intent(Intent.ACTION_VIEW, Uri.parse("https://aistudio.google.com/apikey"))
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                        )
                    }
                }) { Text("Lấy key (Gmail)") }
            }
        }
    }
}
