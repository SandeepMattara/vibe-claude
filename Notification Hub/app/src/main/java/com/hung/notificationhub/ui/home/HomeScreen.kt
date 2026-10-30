package com.hung.notificationhub.ui.home

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.text.format.DateUtils
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Done
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.List
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Badge
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SwipeToDismissBox
import androidx.compose.material3.SwipeToDismissBoxValue
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.rememberSwipeToDismissBoxState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.hung.notificationhub.hubApp
import com.hung.notificationhub.service.HubNotificationListener
import com.hung.notificationhub.ui.AppIcon
import com.hung.notificationhub.ui.hubViewModelFactory
import androidx.core.content.ContextCompat
import com.hung.notificationhub.util.BadgeNotifier
import com.hung.notificationhub.util.NotificationOpener
import com.hung.notificationhub.util.OpenResult
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    onOpenApps: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenBackgroundGuide: () -> Unit,
    onOpenSummary: () -> Unit,
    vm: HomeViewModel = viewModel(factory = hubViewModelFactory { HomeViewModel(it) }),
) {
    val state by vm.state.collectAsStateWithLifecycle()
    val connected by HubNotificationListener.connected.collectAsStateWithLifecycle()
    val settings by LocalContext.current.hubApp.settings.settings.collectAsStateWithLifecycle()
    val context = LocalContext.current
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    var confirmClear by remember { mutableStateOf(false) }
    // App đang thu gọn (bấm vào tên app để xổ/thu)
    var collapsed by rememberSaveable { mutableStateOf(setOf<String>()) }

    // Android 13+: xin quyền hiện notification để có số badge trên icon app
    val notifPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) scope.launch { BadgeNotifier.update(context, state.totalUnread) }
    }
    LaunchedEffect(Unit) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) notifPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
    }

    fun open(group: ConversationGroup) {
        // Mở đúng chat/mail qua contentIntent; nếu hết hạn thì mở app gốc và báo cho mình biết
        when (NotificationOpener.open(context, group.latest)) {
            OpenResult.OPENED_EXACT -> Unit
            OpenResult.OPENED_APP_FALLBACK ->
                scope.launch { snackbar.showSnackbar("Liên kết đã hết hạn, đã mở ${group.latest.appLabel}") }
            OpenResult.FAILED ->
                scope.launch { snackbar.showSnackbar("Không mở được ${group.latest.appLabel}") }
        }
        vm.markRead(group)
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(if (state.totalUnread > 0) "Hub (${state.totalUnread})" else "Notification Hub") },
                actions = {
                    IconButton(onClick = onOpenSummary) { Icon(Icons.Default.Info, "Tóm tắt") }
                    IconButton(onClick = vm::markAllRead) { Icon(Icons.Default.Done, "Đọc hết") }
                    IconButton(onClick = { confirmClear = true }) { Icon(Icons.Default.Delete, "Xoá tất cả") }
                    IconButton(onClick = onOpenApps) {
                        @Suppress("DEPRECATION") Icon(Icons.Default.List, "Chọn app")
                    }
                    IconButton(onClick = onOpenSettings) { Icon(Icons.Default.Settings, "Cài đặt") }
                },
            )
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
        LazyColumn(
            modifier = Modifier.fillMaxSize().padding(padding),
            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            if (!connected) {
                item {
                    Banner(
                        "Service đọc thông báo đang không chạy. Kiểm tra quyền và cài đặt chạy nền.",
                        "Sửa",
                        onOpenBackgroundGuide,
                    )
                }
            }
            if (settings.allowlist.isEmpty()) {
                item { Banner("Chưa chọn app nào để gom thông báo.", "Chọn app", onOpenApps) }
            }
            item {
                FilterRow(state, vm::selectApp, vm::setUnreadOnly)
            }
            if (state.groups.isEmpty()) {
                item {
                    Text(
                        "Chưa có thông báo nào.",
                        modifier = Modifier.fillMaxWidth().padding(32.dp),
                        style = MaterialTheme.typography.bodyLarge,
                    )
                }
            }
            state.groups.forEach { appGroup ->
                val isCollapsed = appGroup.packageName in collapsed
                item(key = "h_${appGroup.packageName}") {
                    AppHeader(appGroup, expanded = !isCollapsed) {
                        collapsed = if (isCollapsed) collapsed - appGroup.packageName else collapsed + appGroup.packageName
                    }
                }
                if (!isCollapsed) items(appGroup.conversations, key = { "c_${it.packageName}_${it.title}" }) { conv ->
                    SwipeToReadRow(conv, onClick = { open(conv) }, onMarkRead = { vm.markRead(conv) })
                }
            }
        }
    }

    if (confirmClear) {
        AlertDialog(
            onDismissRequest = { confirmClear = false },
            title = { Text("Xoá tất cả thông báo?") },
            text = { Text("Toàn bộ thông báo đã lưu và tóm tắt sẽ bị xoá. Danh sách app được chọn và cài đặt vẫn giữ.") },
            confirmButton = { TextButton(onClick = { vm.clearAll(); confirmClear = false }) { Text("Xoá") } },
            dismissButton = { TextButton(onClick = { confirmClear = false }) { Text("Huỷ") } },
        )
    }
}

@Composable
private fun Banner(message: String, action: String, onAction: () -> Unit) {
    Card(modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(message, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
            TextButton(onClick = onAction) { Text(action) }
        }
    }
}

@Composable
private fun FilterRow(state: HomeUiState, onSelectApp: (String?) -> Unit, onUnreadOnly: (Boolean) -> Unit) {
    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        item {
            FilterChip(
                selected = state.unreadOnly,
                onClick = { onUnreadOnly(!state.unreadOnly) },
                label = { Text("Chỉ chưa đọc") },
            )
        }
        item {
            FilterChip(selected = state.selectedApp == null, onClick = { onSelectApp(null) }, label = { Text("Tất cả") })
        }
        items(state.apps, key = { it.first }) { (pkg, label) ->
            FilterChip(
                selected = state.selectedApp == pkg,
                onClick = { onSelectApp(if (state.selectedApp == pkg) null else pkg) },
                label = { Text(label) },
            )
        }
    }
}

@Composable
private fun AppHeader(group: AppGroup, expanded: Boolean, onToggle: () -> Unit) {
    val context = LocalContext.current
    val icon = remember(group.packageName) { context.hubApp.installedApps.iconOf(group.packageName) }
    Row(
        Modifier.fillMaxWidth().clickable(onClick = onToggle).padding(top = 12.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppIcon(icon, 24.dp)
        Spacer(Modifier.width(8.dp))
        Text(group.appLabel, style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
        if (group.unreadCount > 0) Badge { Text("${group.unreadCount}") }
        Icon(if (expanded) Icons.Default.KeyboardArrowUp else Icons.Default.KeyboardArrowDown, if (expanded) "Thu gọn" else "Mở rộng")
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SwipeToReadRow(conv: ConversationGroup, onClick: () -> Unit, onMarkRead: () -> Unit) {
    @Suppress("DEPRECATION")
    val swipeState = rememberSwipeToDismissBoxState(
        confirmValueChange = { value ->
            // Vuốt = đánh dấu đã đọc, rồi trả false để dòng bật lại (không xoá khỏi danh sách)
            if (value != SwipeToDismissBoxValue.Settled) onMarkRead()
            false
        },
    )
    SwipeToDismissBox(
        state = swipeState,
        backgroundContent = {
            Box(
                Modifier.fillMaxSize().background(MaterialTheme.colorScheme.primaryContainer).padding(horizontal = 20.dp),
                contentAlignment = Alignment.CenterStart,
            ) { Icon(Icons.Default.Check, null) }
        },
    ) {
        ConversationRow(conv, onClick, onMarkRead)
    }
}

@Composable
private fun ConversationRow(conv: ConversationGroup, onClick: () -> Unit, onMarkRead: () -> Unit) {
    val unread = conv.unreadCount > 0
    Card(modifier = Modifier.fillMaxWidth().clickable(onClick = onClick)) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        conv.title,
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = if (unread) FontWeight.Bold else FontWeight.Normal,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false),
                    )
                    Spacer(Modifier.width(8.dp))
                    Text(
                        DateUtils.getRelativeTimeSpanString(conv.latest.postTime).toString(),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                Text(
                    conv.latest.text,
                    style = MaterialTheme.typography.bodyMedium,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                    color = if (unread) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            if (unread) {
                Spacer(Modifier.width(8.dp))
                Badge { Text("${conv.unreadCount}") }
                IconButton(onClick = onMarkRead) { Icon(Icons.Default.Check, "Đánh dấu đã đọc") }
            }
        }
    }
}
