package com.hung.vibefood.ui

import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Checkbox
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hung.vibefood.data.Importer
import kotlinx.coroutines.launch

/** Dán text/JSON/bảng dài → nhận dạng danh sách quán → xem trước → lưu vào "Quán của tôi". */
@Composable
fun ImportDialog(vm: MainViewModel, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var text by remember { mutableStateOf("") }
    var drafts by remember { mutableStateOf<List<Importer.Draft>?>(null) }
    var geocode by remember { mutableStateOf(true) }
    var saving by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = { if (!saving) onDismiss() },
        containerColor = C.Bg,
        title = { Text("Nhập danh sách quán") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                val list = drafts
                if (list == null) {
                    Text("Dán JSON, bảng copy từ Google Sheets/Excel, hoặc text (mỗi quán một dòng \"Tên - địa chỉ\" hay một đoạn).",
                        fontSize = 12.sp, color = C.Sub)
                    OutlinedButton(onClick = {
                        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        cm.primaryClip?.getItemAt(0)?.coerceToText(context)?.let { text = it.toString() }
                    }) { Text("Dán từ bộ nhớ tạm", color = C.Text) }
                    OutlinedTextField(text, { text = it }, label = { Text("Nội dung") },
                        modifier = Modifier.fillMaxWidth().heightIn(min = 160.dp, max = 320.dp))
                } else {
                    Text("Nhận dạng được ${list.size} quán", fontWeight = FontWeight.Bold, color = C.Accent)
                    list.take(30).forEach { d ->
                        Column {
                            Text(d.name, fontWeight = FontWeight.Medium, color = C.Text, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text("${d.category} · ${d.address.ifBlank { "(không có địa chỉ)" }}", fontSize = 12.sp, color = C.Sub,
                                maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                    }
                    if (list.size > 30) Text("… và ${list.size - 30} quán nữa", fontSize = 12.sp, color = C.Sub)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Checkbox(geocode, { geocode = it })
                        Text("Tự tìm tọa độ từ địa chỉ (~1 giây/quán, chạy nền)", fontSize = 13.sp)
                    }
                }
            }
        },
        confirmButton = {
            val list = drafts
            if (list == null) TextButton(onClick = { drafts = Importer.parse(text) }, enabled = text.isNotBlank()) { Text("Phân tích") }
            else TextButton(onClick = {
                saving = true
                scope.launch {
                    val n = vm.importDrafts(list, geocode)
                    vm.toast("Đã thêm $n quán" + if (n < list.size) " (bỏ ${list.size - n} quán trùng)" else "")
                    onDismiss()
                }
            }, enabled = list.isNotEmpty() && !saving) { Text("Lưu ${list.size} quán") }
        },
        dismissButton = {
            if (drafts != null) TextButton(onClick = { drafts = null }) { Text("Sửa lại") }
            else TextButton(onClick = onDismiss) { Text("Hủy") }
        },
    )
}
