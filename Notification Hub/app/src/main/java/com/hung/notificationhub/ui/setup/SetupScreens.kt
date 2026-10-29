package com.hung.notificationhub.ui.setup

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.notificationhub.service.HubNotificationListener
import com.hung.notificationhub.util.SystemSettings

/** Màn hình khởi động: kiểm tra quyền đọc notification, hướng dẫn vivo nếu công tắc bị xám. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PermissionScreen(onGranted: () -> Unit) {
    val context = LocalContext.current
    var granted by remember { mutableStateOf(SystemSettings.hasListenerAccess(context)) }

    // Mỗi lần quay lại từ Settings thì kiểm tra lại quyền
    LifecycleResumeEffect(Unit) {
        granted = SystemSettings.hasListenerAccess(context)
        if (granted) HubNotificationListener.rebind(context)
        onPauseOrDispose { }
    }

    Scaffold(topBar = { TopAppBar(title = { Text("Cấp quyền") }) }) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).padding(16.dp).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                if (granted) "✅ Đã có quyền đọc thông báo." else "Notification Hub cần quyền \"Truy cập thông báo\" để gom tin.",
                style = MaterialTheme.typography.titleMedium,
            )
            if (!granted) {
                Button(onClick = { SystemSettings.openListenerSettings(context) }, modifier = Modifier.fillMaxWidth()) {
                    Text("Mở trang Truy cập thông báo")
                }
                Card {
                    Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Công tắc bị xám, không bật được?", style = MaterialTheme.typography.titleSmall)
                        Text(
                            "Android 13+ (và Origin OS) chặn quyền này với app cài bằng APK. Cách mở:\n" +
                                "1. Bấm nút bên dưới để vào Thông tin ứng dụng.\n" +
                                "2. Bấm menu 3 chấm ở góc trên bên phải.\n" +
                                "3. Chọn \"Cho phép cài đặt bị hạn chế\" và xác nhận.\n" +
                                "4. Quay lại, bấm \"Mở trang Truy cập thông báo\" và bật Notification Hub.\n" +
                                "Nếu không thấy menu 3 chấm: thử bật công tắc một lần (bị từ chối) rồi quay lại Thông tin ứng dụng, menu sẽ xuất hiện.",
                            style = MaterialTheme.typography.bodyMedium,
                        )
                        OutlinedButton(onClick = { SystemSettings.openAppDetails(context) }) {
                            Text("Mở Thông tin ứng dụng")
                        }
                    }
                }
            }
            Button(onClick = onGranted, enabled = granted, modifier = Modifier.fillMaxWidth()) { Text("Tiếp tục") }
        }
    }
}

/** Hướng dẫn giữ service chạy nền trên vivo / Origin OS. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BackgroundGuideScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val connected by HubNotificationListener.connected.collectAsStateWithLifecycle()
    var hasAccess by remember { mutableStateOf(SystemSettings.hasListenerAccess(context)) }
    var batteryOk by remember { mutableStateOf(SystemSettings.isIgnoringBatteryOptimizations(context)) }

    LifecycleResumeEffect(Unit) {
        hasAccess = SystemSettings.hasListenerAccess(context)
        batteryOk = SystemSettings.isIgnoringBatteryOptimizations(context)
        onPauseOrDispose { }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Giữ app chạy nền") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Quay lại") }
                },
            )
        },
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).padding(16.dp).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            GuideCard(
                title = "Trạng thái service",
                body = when {
                    !hasAccess -> "❌ Chưa có quyền Truy cập thông báo."
                    connected -> "✅ Đang kết nối, đang nhận thông báo."
                    else -> "⚠️ Có quyền nhưng service chưa kết nối. Bấm \"Kết nối lại\"; nếu vẫn không được, tắt rồi bật lại quyền."
                },
                actions = listOf(
                    "Kết nối lại" to { HubNotificationListener.rebind(context) },
                    "Trang quyền" to { SystemSettings.openListenerSettings(context) },
                ),
            )
            GuideCard(
                title = "1. Tắt tối ưu pin",
                body = if (batteryOk) "✅ Đã bỏ tối ưu pin." else "Chọn \"Cho phép\" để hệ thống không giới hạn app khi chạy nền.",
                actions = listOf("Bỏ tối ưu pin" to { SystemSettings.requestIgnoreBatteryOptimizations(context) }),
            )
            GuideCard(
                title = "2. Cho phép hoạt động nền cao",
                body = "Origin OS: Thông tin ứng dụng > Pin (Sử dụng pin) > bật \"Cho phép hoạt động nền cao\" / \"Không hạn chế\".",
                actions = listOf("Mở trang pin của app" to { SystemSettings.openBatteryUsage(context) }),
            )
            GuideCard(
                title = "3. Bật tự khởi động",
                body = "i Manager / Cài đặt > Ứng dụng > Tự khởi động (hoặc Quản lý khởi động) > bật Notification Hub.",
                actions = listOf("Mở Tự khởi động" to { SystemSettings.openVivoAutoStart(context) }),
            )
            GuideCard(
                title = "4. Khoá app trong đa nhiệm",
                body = "Mặc định app đã tự ẩn khỏi đa nhiệm (Cài đặt > Ẩn khỏi màn hình đa nhiệm) nên không bị vuốt tắt. " +
                    "Nếu tắt tuỳ chọn đó: vào đa nhiệm, kéo thẻ app xuống hoặc bấm biểu tượng khoá. Android không cho app tự khoá bằng code.",
                actions = emptyList(),
            )
        }
    }
}

@Composable
private fun GuideCard(title: String, body: String, actions: List<Pair<String, () -> Unit>>) {
    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(title, style = MaterialTheme.typography.titleSmall)
            Text(body, style = MaterialTheme.typography.bodyMedium)
            actions.forEach { (label, action) -> TextButton(onClick = action) { Text(label) } }
        }
    }
}
