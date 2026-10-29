package com.leicalook.app.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import com.leicalook.app.analyze.QrTools
import com.leicalook.app.model.Base
import com.leicalook.app.model.FilterItem
import com.leicalook.app.model.Groups

private const val ALL = "Tất cả"

@Composable
fun LibraryScreen(vm: AppViewModel, onBackup: () -> Unit, onRestore: () -> Unit, onPick: (FilterItem) -> Unit) {
    var toDelete by remember { mutableStateOf<FilterItem?>(null) }
    var qrFor by remember { mutableStateOf<FilterItem?>(null) }
    val groups = vm.store.groupsWithItems()
    val state = vm.store.state // đọc để recompose khi dữ liệu đổi
    var sel by remember { mutableStateOf(ALL) }
    var query by remember { mutableStateOf("") }
    var collapsed by remember { mutableStateOf(setOf<String>()) }
    if (sel != ALL && sel !in groups) sel = ALL
    val q = query.trim().lowercase()
    fun itemsOf(g: String) = vm.store.forGroup(g).filter { q.isEmpty() || it.name.lowercase().contains(q) }
    val shown = (if (sel == ALL) groups else listOf(sel)).map { it to itemsOf(it) }
        .filter { (_, items) -> q.isEmpty() || items.isNotEmpty() }

    Column(Modifier.fillMaxSize()) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            Text("Bộ lọc", style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
            OutlinedButton(onClick = onBackup) { Text("Sao lưu") }
            Box(Modifier.size(8.dp))
            OutlinedButton(onClick = onRestore) { Text("Khôi phục") }
        }
        OutlinedTextField(
            value = query, onValueChange = { query = it.take(40) }, singleLine = true,
            placeholder = { Text("Tìm filter theo tên…") },
            trailingIcon = { if (query.isNotEmpty()) TextButton(onClick = { query = "" }) { Text("Xoá") } },
            modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
        )
        LazyRow(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            item {
                FilterChip(selected = sel == ALL, onClick = { sel = ALL }, label = { Text("Tất cả (${groups.filter { it != Groups.FAVORITES }.sumOf { vm.store.forGroup(it).size }})") })
            }
            items(groups) { g ->
                FilterChip(selected = sel == g, onClick = { sel = g }, label = { Text("${if (g == Groups.FAVORITES) "★ " else ""}$g (${vm.store.forGroup(g).size})") })
            }
        }
        if (sel == ALL && q.isEmpty()) Row(Modifier.padding(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            TextButton(onClick = { collapsed = groups.toSet() }, contentPadding = PaddingValues(0.dp)) { Text("Thu gọn tất cả", style = MaterialTheme.typography.bodySmall) }
            TextButton(onClick = { collapsed = emptySet() }, contentPadding = PaddingValues(0.dp)) { Text("Mở tất cả", style = MaterialTheme.typography.bodySmall) }
        }
        Text(
            "Filter dùng nhiều tự nổi lên đầu mỗi nhóm. Bấm ★ để thêm vào Yêu thích.",
            style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 16.dp).padding(bottom = 4.dp),
        )
        LazyColumn(Modifier.fillMaxSize()) {
            if (shown.isEmpty()) item { Text("Không tìm thấy filter nào.", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(16.dp)) }
            for ((g, items) in shown) {
                val isCollapsed = sel == ALL && q.isEmpty() && g in collapsed
                item(key = "h_$g") {
                    Text(
                        (if (isCollapsed) "▸ " else "▾ ") + (if (g == Groups.FAVORITES) "★ $g" else g) + " (${items.size})",
                        style = MaterialTheme.typography.titleSmall, color = if (g == Groups.FAVORITES) Gold else LeicaRed,
                        modifier = Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.background)
                            .clickable(enabled = sel == ALL && q.isEmpty()) { collapsed = if (g in collapsed) collapsed - g else collapsed + g }
                            .padding(horizontal = 16.dp, vertical = 10.dp),
                    )
                }
                if (isCollapsed) continue
                if (items.isEmpty()) item(key = "e_$g") {
                    Text("Chưa có filter yêu thích. Bấm ★ ở bất kỳ filter nào.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp))
                }
                items(items, key = { "${g}_${it.id}" }) { f ->
                    LaunchedEffect(f.id) { vm.ensureThumb(f) }
                    Row(
                        Modifier.fillMaxWidth().clickable { onPick(f) }.padding(horizontal = 16.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Box(Modifier.size(64.dp, 48.dp).clip(RoundedCornerShape(8.dp)).background(MaterialTheme.colorScheme.surfaceVariant)) {
                            vm.thumbs[f.id]?.let { Image(it, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize()) }
                        }
                        Column(Modifier.weight(1f)) {
                            Text(f.name, style = MaterialTheme.typography.bodyLarge, maxLines = 1)
                            val used = vm.store.usage(f.id)
                            Text(
                                (if (g == Groups.FAVORITES) f.group + " · " else "") + Base.label(f.params.base) + (if (used > 0) " · dùng $used lần" else "") + (if (!f.builtin) " · của bạn" else ""),
                                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                        IconButton(onClick = { vm.toggleFav(f.id) }) {
                            Icon(Icons.Filled.Star, "Yêu thích", tint = if (vm.store.isFav(f.id)) Gold else Color(0xFF555555))
                        }
                        TextButton(onClick = { qrFor = f }, contentPadding = PaddingValues(horizontal = 6.dp)) { Text("QR") }
                        IconButton(onClick = { toDelete = f }) { Icon(Icons.Filled.Delete, "Xoá", tint = MaterialTheme.colorScheme.onSurfaceVariant) }
                    }
                }
            }
            item { Box(Modifier.size(24.dp)) }
        }
    }

    toDelete?.let { f ->
        AlertDialog(
            onDismissRequest = { toDelete = null },
            title = { Text("Xoá “${f.name}”?") },
            text = { Text(if (f.builtin) "Filter có sẵn sẽ được ẩn. Có thể khôi phục lại trong Cài đặt." else "Filter này sẽ bị xoá vĩnh viễn (trừ khi bạn đã sao lưu).") },
            confirmButton = { TextButton(onClick = { vm.delete(f); toDelete = null }) { Text("Xoá", color = MaterialTheme.colorScheme.error) } },
            dismissButton = { TextButton(onClick = { toDelete = null }) { Text("Huỷ") } },
        )
    }
    qrFor?.let { f -> QrDialog(vm, f) { qrFor = null } }
}

@Composable
fun QrDialog(vm: AppViewModel, f: FilterItem, onClose: () -> Unit) {
    val text = remember(f.id) { vm.shareText(f) }
    val bmp = remember(f.id) { QrTools.encode(text, 720).asImageBitmap() }
    AlertDialog(
        onDismissRequest = onClose,
        title = { Text(f.name) },
        text = {
            Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.fillMaxWidth()) {
                Image(bmp, "QR", modifier = Modifier.size(260.dp).clip(RoundedCornerShape(8.dp)))
                Text("Người dùng Leica Look khác quét mã này để nhận filter của bạn.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(top = 10.dp))
            }
        },
        confirmButton = { TextButton(onClick = { vm.saveShareCard(f) }) { Text("Lưu thẻ filter vào ảnh", color = LeicaRed) } },
        dismissButton = { TextButton(onClick = onClose) { Text("Đóng") } },
    )
}
