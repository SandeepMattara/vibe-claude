package com.hung.notificationhub.ui.summary

import android.text.format.DateUtils
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.runtime.rememberCoroutineScope
import com.hung.notificationhub.util.AiApp
import com.hung.notificationhub.util.AiAppSharer
import kotlinx.coroutines.launch
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.hung.notificationhub.hubApp
import kotlinx.coroutines.delay
import com.hung.notificationhub.ui.AppIcon
import com.hung.notificationhub.ui.hubViewModelFactory

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SummaryScreen(
    onBack: () -> Unit,
    onOpenSettings: () -> Unit,
    vm: SummaryViewModel = viewModel(factory = hubViewModelFactory { SummaryViewModel(it) }),
) {
    val state by vm.state.collectAsStateWithLifecycle()
    val loading by vm.loading.collectAsStateWithLifecycle()
    val error by vm.error.collectAsStateWithLifecycle()
    val progress by vm.progress.collectAsStateWithLifecycle()
    val startedAt by vm.startedAt.collectAsStateWithLifecycle()
    val status by vm.status.collectAsStateWithLifecycle()
    var confirmClear by remember { mutableStateOf(false) }
    var collapsed by rememberSaveable { mutableStateOf(setOf<String>()) }
    val context = LocalContext.current
    val aiApps = remember { AiAppSharer.installed(context) }
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    fun share(ai: AiApp, text: String) {
        if (!AiAppSharer.share(context, ai, text)) scope.launch { snackbar.showSnackbar("Không mở được ${ai.label}") }
    }

    Scaffold(
        snackbarHost = { SnackbarHost(snackbar) },
        topBar = {
            TopAppBar(
                title = { Text("Tóm tắt") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Quay lại") }
                },
                actions = {
                    TextButton(onClick = { confirmClear = true }, enabled = !loading) { Text("Xoá") }
                },
            )
        },
    ) { padding ->
        LazyColumn(
            modifier = Modifier.fillMaxSize().padding(padding),
            contentPadding = PaddingValues(12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            if (state.clearedAt > 0) {
                item {
                    Text(
                        "Đang tính tin từ " + DateUtils.formatDateTime(
                            LocalContext.current,
                            state.clearedAt,
                            DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_NUMERIC_DATE,
                        ) + " (lần Xoá gần nhất)",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    FilterChip(!state.unreadOnly, { vm.setUnreadOnly(false) }, { Text("Tất cả") })
                    FilterChip(state.unreadOnly, { vm.setUnreadOnly(true) }, { Text("Có tin chưa đọc") })
                }
            }
            item {
                OutlinedTextField(
                    value = state.query,
                    onValueChange = vm::setQuery,
                    leadingIcon = { Icon(Icons.Default.Search, null) },
                    trailingIcon = {
                        if (state.query.isNotEmpty()) {
                            IconButton(onClick = { vm.setQuery("") }) { Icon(Icons.Default.Clear, "Xoá") }
                        }
                    },
                    placeholder = { Text("Lọc theo tên người / cuộc chat") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
            item {
                AiBar(state, loading, progress, startedAt, status, error, vm::summarizeWithAi, vm::dismissError, onOpenSettings)
            }
            if (state.apps.isEmpty()) {
                item { Text(if (state.query.isBlank()) "Không có tin nào." else "Không có ai khớp \"${state.query}\".", Modifier.padding(24.dp)) }
            }
            items(state.apps, key = { it.packageName }) { app ->
                val isCollapsed = app.packageName in collapsed
                AppCard(
                    app,
                    expanded = !isCollapsed,
                    onToggle = {
                        collapsed = if (isCollapsed) collapsed - app.packageName else collapsed + app.packageName
                    },
                    aiApps = aiApps,
                    onAskApp = { ai ->
                        share(ai, AiAppSharer.promptForApp(context, app.appLabel, vm.messagesOf(app.packageName)))
                    },
                    onAskPerson = { person, ai ->
                        share(
                            ai,
                            AiAppSharer.promptForConversation(
                                context, app.appLabel, person.title, vm.messagesOf(app.packageName, person.title),
                            ),
                        )
                    },
                )
            }
        }
    }

    if (confirmClear) {
        AlertDialog(
            onDismissRequest = { confirmClear = false },
            title = { Text("Xoá tóm tắt?") },
            text = {
                Text(
                    "Lần tóm tắt sau chỉ dùng tin đến sau lúc này. Thông báo cũ vẫn giữ ở màn hình chính " +
                        "và tự xoá theo thời hạn lưu trong Cài đặt.",
                )
            },
            confirmButton = { TextButton(onClick = { vm.clearSummaries(); confirmClear = false }) { Text("Xoá") } },
            dismissButton = { TextButton(onClick = { confirmClear = false }) { Text("Huỷ") } },
        )
    }
}

@Composable
private fun AiBar(
    state: SummaryUiState,
    loading: Boolean,
    progress: Pair<Int, Int>,
    startedAt: Long,
    status: String,
    error: String?,
    onSummarize: () -> Unit,
    onDismissError: () -> Unit,
    onOpenSettings: () -> Unit,
) {
    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            if (!state.aiReady) {
                Text(
                    "Tóm tắt AI đang tắt. Bật Gemini và nhập API key trong Cài đặt.",
                    style = MaterialTheme.typography.bodyMedium,
                )
                TextButton(onClick = onOpenSettings) { Text("Mở Cài đặt") }
                return@Column
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    if (state.pendingCount > 0) "${state.pendingCount} cuộc chat chưa có tóm tắt mới"
                    else "Tóm tắt đã cập nhật",
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.weight(1f),
                )
                if (loading) {
                    CircularProgressIndicator(Modifier.size(24.dp))
                } else {
                    Button(onClick = onSummarize, enabled = state.pendingCount > 0) { Text("Tóm tắt bằng AI") }
                }
            }
            if (loading) LoadingStatus(progress, startedAt, status)
            Text(
                "Tóm tắt cả tin đã đọc và chưa đọc, lưu lại trên máy. Chỉ gửi lên Gemini khi bấm nút; đã che OTP, mỗi tin tối đa 200 ký tự.",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            if (error != null) {
                Text(error, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
                TextButton(onClick = onDismissError) { Text("Ẩn lỗi") }
            }
        }
    }
}

@Composable
private fun LoadingStatus(progress: Pair<Int, Int>, startedAt: Long, status: String) {
    // Đếm giây đang chờ để biết app vẫn chạy chứ không treo
    var elapsed by remember { mutableLongStateOf(0L) }
    LaunchedEffect(startedAt) {
        while (true) {
            elapsed = (System.currentTimeMillis() - startedAt) / 1000
            delay(1_000)
        }
    }
    val (done, total) = progress
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        if (total > 0) {
            LinearProgressIndicator(progress = { done.toFloat() / total }, modifier = Modifier.fillMaxWidth())
        } else {
            LinearProgressIndicator(Modifier.fillMaxWidth())
        }
        Text(
            buildString {
                append(status.ifEmpty { "Đang chờ Gemini…" })
                if (total > 0) append(" · lô $done/$total")
                append(" · ${elapsed}s")
            },
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.primary,
        )
    }
}

/** Nút "Hỏi sâu": đẩy tin sang ChatGPT / Claude, điền sẵn trong ô chat. */
@Composable
private fun AskAiButton(aiApps: List<AiApp>, onAsk: (AiApp) -> Unit) {
    if (aiApps.isEmpty()) return
    var open by remember { mutableStateOf(false) }
    Box {
        TextButton(onClick = { if (aiApps.size == 1) onAsk(aiApps.first()) else open = true }) {
            Text(if (aiApps.size == 1) "Hỏi ${aiApps.first().label}" else "Hỏi sâu")
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            aiApps.forEach { ai ->
                DropdownMenuItem(text = { Text("Hỏi ${ai.label}") }, onClick = { open = false; onAsk(ai) })
            }
        }
    }
}

@Composable
private fun AppCard(
    app: AppSummary,
    expanded: Boolean,
    onToggle: () -> Unit,
    aiApps: List<AiApp>,
    onAskApp: (AiApp) -> Unit,
    onAskPerson: (PersonSummary, AiApp) -> Unit,
) {
    val context = LocalContext.current
    val icon = remember(app.packageName) { context.hubApp.installedApps.iconOf(app.packageName) }
    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(12.dp)) {
            Row(Modifier.clickable(onClick = onToggle), verticalAlignment = Alignment.CenterVertically) {
                AppIcon(icon, 28.dp)
                Spacer(Modifier.width(8.dp))
                Text(app.appLabel, style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                AskAiButton(aiApps, onAskApp)
                Icon(
                    if (expanded) Icons.Default.KeyboardArrowUp else Icons.Default.KeyboardArrowDown,
                    if (expanded) "Thu gọn" else "Mở rộng",
                )
            }
            Text(
                "Tổng ${app.total} · Đã đọc ${app.read} · Chưa đọc ${app.unread}",
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier.padding(top = 4.dp, bottom = 4.dp),
            )
            if (expanded) app.people.forEachIndexed { i, person ->
                if (i > 0) HorizontalDivider(Modifier.padding(vertical = 6.dp))
                PersonRow(person) { AskAiButton(aiApps) { ai -> onAskPerson(person, ai) } }
            }
            if (expanded && app.people.isEmpty()) {
                Text("Không có tin chưa đọc.", style = MaterialTheme.typography.bodySmall)
            }
        }
    }
}

@Composable
private fun PersonRow(p: PersonSummary, actions: @Composable () -> Unit) {
    Column(Modifier.padding(top = 4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                p.title,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = if (p.unread > 0) FontWeight.Bold else FontWeight.Normal,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            Text(
                "${p.total} tin · ${p.unread} chưa đọc · " +
                    DateUtils.getRelativeTimeSpanString(p.latestTime),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        if (p.summary != null) {
            Text(p.summary, style = MaterialTheme.typography.bodyMedium)
        } else {
            // Chưa có tóm tắt AI: hiện tin mới nhất để vẫn nắm được nội dung
            Text(
                "Mới nhất: ${p.latestText}",
                style = MaterialTheme.typography.bodyMedium,
                fontStyle = FontStyle.Italic,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) { actions() }
    }
}
