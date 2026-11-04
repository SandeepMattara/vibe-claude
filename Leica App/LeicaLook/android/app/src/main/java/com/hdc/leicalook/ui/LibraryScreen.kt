package com.hdc.leicalook.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hdc.leicalook.ads.NativeAdCard
import com.hdc.leicalook.model.Base
import com.hdc.leicalook.model.FilterItem
import com.hdc.leicalook.model.Groups

private const val ROWS_PER_NATIVE = 10

/** Tab Bộ lọc: nhóm thu gọn/mở rộng, tìm kiếm. Bấm một filter là áp ngay lên ảnh đang chọn (không rời tab). */
@Composable
fun LibraryScreen(vm: AppViewModel, goStudio: () -> Unit) {
    var query by remember { mutableStateOf("") }
    val expanded = remember { mutableStateListOf<String>() }
    var seeded by remember { mutableStateOf(false) }
    var toDelete by remember { mutableStateOf<FilterItem?>(null) }
    var menu by remember { mutableStateOf(false) }
    val state = vm.store.state          // đọc để vẽ lại khi dữ liệu đổi
    val q = query.trim().lowercase()
    val sections = vm.store.groupsWithItems().mapNotNull { g ->
        val items = vm.store.forGroup(g).filter { q.isEmpty() || it.name.lowercase().contains(q) }
        if (items.isEmpty()) null else g to items
    }
    LaunchedEffect(sections.firstOrNull()?.first) {
        if (!seeded && sections.isNotEmpty()) { seeded = true; expanded.add(sections.first().first) }
    }
    fun isOpen(g: String) = q.isNotEmpty() || g in expanded

    Column(Modifier.fillMaxSize()) {
        // ô tìm kiếm mảnh + menu mở/thu gọn tất cả
        Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Row(
                Modifier.weight(1f).clip(RoundedCornerShape(10.dp)).background(MaterialTheme.colorScheme.surfaceVariant).padding(horizontal = 10.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("⌕", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(end = 6.dp))
                Box(Modifier.weight(1f)) {
                    if (query.isEmpty()) Text(L("Tìm filter"), color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 14.sp)
                    BasicTextField(query, { query = it.take(40) }, singleLine = true, textStyle = TextStyle(color = Color.White, fontSize = 14.sp), cursorBrush = SolidColor(LeicaRed), modifier = Modifier.fillMaxWidth())
                }
                if (query.isNotEmpty()) Text("✕", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.clickable { query = "" }.padding(start = 6.dp))
            }
            Box {
                Text("⋯", fontSize = 22.sp, color = Color.White, modifier = Modifier.clickable { menu = true }.padding(horizontal = 12.dp))
                DropdownMenu(menu, { menu = false }) {
                    DropdownMenuItem(text = { Text(L("Mở rộng tất cả")) }, onClick = { expanded.clear(); expanded.addAll(sections.map { it.first }); menu = false })
                    DropdownMenuItem(text = { Text(L("Thu gọn tất cả")) }, onClick = { expanded.clear(); menu = false })
                }
            }
        }
        LazyColumn(Modifier.weight(1f).fillMaxWidth()) {
            if (sections.isEmpty()) item("empty") {
                Text(if (q.isEmpty()) L("Chưa có filter nào.") else Lp("Không tìm thấy “%@”.", query), color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(16.dp))
            }
            var shown = 0           // đếm liên tục các filter đang hiện để cứ 10 filter chèn 1 quảng cáo native
            for ((g, items) in sections) {
                item("h$g") {
                    Row(
                        Modifier.fillMaxWidth().clickable { if (g in expanded) expanded.remove(g) else expanded.add(g) }.padding(horizontal = 16.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(if (isOpen(g)) "▾" else "▸", color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(end = 8.dp))
                        Text("${L(g)} · ${items.size}", fontSize = 15.sp, fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
                if (isOpen(g)) for (f in items) {
                    shown++
                    val adSlot = if (q.isEmpty() && shown % ROWS_PER_NATIVE == 0) shown / ROWS_PER_NATIVE - 1 else -1
                    item("$g/${f.id}") {
                        LaunchedEffect(f.id) { vm.ensureThumb(f) }
                        Column {
                            FilterRow(vm, f, onClick = {
                                vm.select(f)
                                if (f.group in vm.store.groupsWithItems()) vm.group = f.group
                                if (!vm.hasPhoto) vm.message = Lp("Hãy chọn ảnh ở tab Ảnh để dùng filter “%@”", f.name)
                            }, onLong = { toDelete = f })
                            HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant, modifier = Modifier.padding(start = 92.dp))
                            if (adSlot >= 0) NativeAdCard(adSlot, Modifier.padding(horizontal = 14.dp, vertical = 6.dp))
                        }
                    }
                }
            }
        }
        // ảnh đang chọn với filter vừa bấm
        val img = vm.preview
        if (vm.hasPhoto && img != null) {
            Row(Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(horizontal = 14.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Image(img, null, contentScale = ContentScale.Crop, modifier = Modifier.size(96.dp, 72.dp).clip(RoundedCornerShape(8.dp)))
                Column(Modifier.weight(1f).padding(horizontal = 12.dp)) {
                    Text(vm.selected?.name ?: L("Ảnh gốc"), fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(L("Đã áp dụng lên ảnh đang chọn"), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                TextButton(onClick = goStudio) { Text(L("Mở"), color = LeicaRed) }
            }
        }
    }

    toDelete?.let { f ->
        AlertDialog(
            onDismissRequest = { toDelete = null },
            title = { Text(if (f.builtin) Lp("Ẩn “%@”?", f.name) else Lp("Xoá “%@”?", f.name)) },
            text = { if (f.builtin) Text(L("Filter có sẵn chỉ bị ẩn, có thể khôi phục trong Cài đặt.")) },
            confirmButton = { TextButton(onClick = { vm.delete(f); toDelete = null }) { Text(L(if (f.builtin) "Ẩn" else "Xoá"), color = MaterialTheme.colorScheme.error) } },
            dismissButton = { TextButton(onClick = { toDelete = null }) { Text(L("Huỷ")) } },
        )
    }
}

@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
private fun FilterRow(vm: AppViewModel, f: FilterItem, onClick: () -> Unit, onLong: () -> Unit) {
    val selected = vm.selectedId == f.id
    Row(
        Modifier.fillMaxWidth().combinedClickable(onClick = onClick, onLongClick = onLong).padding(horizontal = 14.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(64.dp, 48.dp).clip(RoundedCornerShape(8.dp)).background(MaterialTheme.colorScheme.surfaceVariant).border(if (selected) 2.dp else 0.dp, if (selected) LeicaRed else Color.Transparent, RoundedCornerShape(8.dp))) {
            vm.thumbs[f.id]?.let { Image(it, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize()) }
        }
        Column(Modifier.weight(1f).padding(start = 14.dp)) {
            Text(f.name, maxLines = 1, overflow = TextOverflow.Ellipsis)
            val used = vm.store.usage(f.id)
            Text(Base.label(f.params.base) + (if (f.builtin) "" else L(" · của bạn")) + (if (used > 0) Lp(" · dùng %lld lần", used) else ""), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        IconButton(onClick = { vm.toggleFav(f.id) }) {
            Icon(Icons.Filled.Star, null, tint = if (vm.store.isFav(f.id)) Gold else Color(0xFF555555))
        }
    }
}
