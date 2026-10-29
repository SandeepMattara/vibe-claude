package com.hung.vibefood.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.hung.vibefood.data.ManualPlace
import com.hung.vibefood.data.PlaceEntity
import com.hung.vibefood.data.PlaceItem
import com.hung.vibefood.data.Source
import com.hung.vibefood.net.GeoResult
import com.hung.vibefood.util.Geo
import com.hung.vibefood.util.Intents
import kotlinx.coroutines.launch

@Composable
fun ScoreRow(score: Int?, onChange: (Int?) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        (1..5).forEach { i ->
            IconButton(onClick = { onChange(if (score == i) null else i) }, modifier = Modifier.size(40.dp)) {
                Icon(Icons.Filled.Star, "$i", tint = if ((score ?: 0) >= i) C.Star else C.ChipBorder)
            }
        }
        Text(score?.let { "$it/5" } ?: "chưa chấm", fontSize = 13.sp, color = C.Sub)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun CategoryPicker(options: List<String>, value: String, onChange: (String) -> Unit) {
    OutlinedTextField(value, onChange, label = { Text("Loại / món") }, singleLine = true, modifier = Modifier.fillMaxWidth())
    Spacer(Modifier.height(6.dp))
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        options.forEach { c ->
            TextButton(onClick = { onChange(c) }, contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 10.dp)) {
                Text(c, color = if (c == value) C.Accent else C.Sub2, fontWeight = if (c == value) FontWeight.Bold else FontWeight.Normal)
            }
        }
    }
}

private sealed interface GeoState {
    data object None : GeoState
    data object Loading : GeoState
    data class Found(val r: GeoResult) : GeoState
    data object NotFound : GeoState
}

/** Thêm/sửa quán tự nhập. Đổi địa chỉ ra tọa độ và cho xác nhận trước khi lưu. */
@Composable
fun ManualPlaceDialog(vm: MainViewModel, initial: ManualPlace?, defaultCategory: String? = null, onDismiss: () -> Unit) {
    val settings by vm.settings.collectAsStateWithLifecycle()
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf(initial?.name.orEmpty()) }
    var address by remember { mutableStateOf(initial?.address.orEmpty()) }
    var phone by remember { mutableStateOf(initial?.phone.orEmpty()) }
    var category by remember { mutableStateOf(initial?.category ?: defaultCategory ?: "Quán ăn") }
    var note by remember { mutableStateOf(initial?.note.orEmpty()) }
    var score by remember { mutableStateOf(initial?.myScore) }
    // Sửa quán đã có tọa độ mà không đổi địa chỉ → giữ tọa độ cũ
    var geo by remember {
        mutableStateOf<GeoState>(
            if (initial?.lat != null) GeoState.Found(GeoResult(initial.address, initial.lat, initial.lng!!)) else GeoState.None
        )
    }

    fun lookup() {
        geo = GeoState.Loading
        scope.launch { geo = vm.geocode(address.trim())?.let { GeoState.Found(it) } ?: GeoState.NotFound }
    }

    fun save(useGeo: GeoResult?) {
        vm.saveManual(
            ManualPlace(
                id = initial?.id ?: 0,
                name = name.trim(), address = useGeo?.address ?: address.trim(),
                phone = phone.trim().ifBlank { null }, category = category.trim().ifBlank { "Quán ăn" },
                lat = useGeo?.lat, lng = useGeo?.lng, note = note.trim().ifBlank { null }, myScore = score,
                createdAt = initial?.createdAt ?: System.currentTimeMillis(),
            )
        )
        onDismiss()
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = C.Bg,
        title = { Text(if (initial == null) "Thêm quán của tôi" else "Sửa quán") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(name, { name = it }, label = { Text("Tên quán *") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(
                    address, { address = it; geo = GeoState.None },
                    label = { Text("Địa chỉ *") }, placeholder = { Text("12 Quang Trung, Gò Vấp, TP.HCM") },
                    modifier = Modifier.fillMaxWidth(),
                )
                when (val g = geo) {
                    GeoState.None -> OutlinedButton(onClick = ::lookup, enabled = address.isNotBlank()) { Text("Tìm tọa độ") }
                    GeoState.Loading -> CircularProgressIndicator(Modifier.size(24.dp))
                    is GeoState.Found -> Column(
                        Modifier.fillMaxWidth().padding(vertical = 4.dp)
                    ) {
                        Text("Địa chỉ chuẩn hóa:", fontSize = 12.sp, color = C.Sub)
                        Text(g.r.address, fontWeight = FontWeight.Medium, color = C.Text)
                        Text("%.5f, %.5f".format(g.r.lat, g.r.lng), fontSize = 12.sp, color = C.Sub)
                        TextButton(onClick = ::lookup) { Text("Không đúng? Sửa địa chỉ rồi thử lại") }
                    }
                    GeoState.NotFound -> Column {
                        Text("Không tìm ra tọa độ. Vẫn lưu được (chưa có tọa độ, chỉ đường bằng địa chỉ).", fontSize = 13.sp, color = C.ManualFg)
                        TextButton(onClick = ::lookup) { Text("Thử lại") }
                    }
                }
                OutlinedTextField(
                    phone, { phone = it }, label = { Text("Số điện thoại (tùy chọn)") }, singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone), modifier = Modifier.fillMaxWidth(),
                )
                CategoryPicker(settings.categories, category) { category = it }
                OutlinedTextField(note, { note = it }, label = { Text("Ghi chú") }, modifier = Modifier.fillMaxWidth())
                Text("Điểm của tôi", fontSize = 13.sp, color = C.Sub)
                ScoreRow(score) { score = it }
            }
        },
        confirmButton = {
            val ok = name.isNotBlank() && address.isNotBlank() && geo != GeoState.Loading
            when (val g = geo) {
                is GeoState.Found -> TextButton(onClick = { save(g.r) }, enabled = ok) { Text("Xác nhận & lưu") }
                GeoState.NotFound -> TextButton(onClick = { save(null) }, enabled = ok) { Text("Lưu không tọa độ") }
                else -> TextButton(onClick = ::lookup, enabled = ok) { Text("Tiếp tục") }
            }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Hủy") } },
    )
}

/** Chi tiết quán: chỉ đường, Google Maps, gọi, yêu thích, ghi chú, điểm, sửa loại. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PlaceDetailSheet(vm: MainViewModel, item: PlaceItem, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val settings by vm.settings.collectAsStateWithLifecycle()
    var google by remember { mutableStateOf<PlaceEntity?>(null) }
    var manual by remember { mutableStateOf<ManualPlace?>(null) }
    var editManual by remember { mutableStateOf(false) }
    var confirmDelete by remember { mutableStateOf(false) }

    LaunchedEffect(item.key) {
        if (item.source == Source.GOOGLE) google = vm.googlePlace(item.key)
        else manual = vm.manualPlace(item.key.toLong())
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = C.Bg) {
        Column(
            Modifier.padding(horizontal = 20.dp).padding(bottom = 24.dp).verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(item.name, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = C.Text, modifier = Modifier.weight(1f))
                if (item.source == Source.GOOGLE) google?.let { g ->
                    IconButton(onClick = { google = g.copy(isFavorite = !g.isFavorite).also(vm::updateGoogle) }) {
                        Icon(Icons.Filled.Star, "Yêu thích", tint = if (g.isFavorite) C.Star else C.ChipBorder)
                    }
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                SourceTag(item.source)
                Text("  ${item.address}", fontSize = 13.sp, color = C.Sub)
            }
            if (item.distance != null) Text("Cách ${Geo.formatDistance(item.distance)}", fontSize = 13.sp, color = C.Sub)

            Button(
                onClick = { Intents.navigate(context, item) }, modifier = Modifier.fillMaxWidth().height(48.dp),
                shape = RoundedCornerShape(14.dp), colors = ButtonDefaults.buttonColors(containerColor = C.Accent),
            ) { Text("Chỉ đường", fontWeight = FontWeight.Bold) }
            OutlinedButton(onClick = { Intents.openInMaps(context, item) }, modifier = Modifier.fillMaxWidth()) {
                Text("Xem trên Google Maps", color = C.Text)
            }
            item.phone?.let { ph ->
                OutlinedButton(onClick = { Intents.dial(context, ph) }, modifier = Modifier.fillMaxWidth()) { Text("Gọi $ph", color = C.Text) }
            }

            google?.let { g ->
                var note by remember(g.placeId) { mutableStateOf(g.myNote.orEmpty()) }
                var cat by remember(g.placeId) { mutableStateOf(g.category) }
                Text("Điểm của tôi", fontSize = 13.sp, color = C.Sub)
                ScoreRow(g.myScore) { google = g.copy(myScore = it).also(vm::updateGoogle) }
                OutlinedTextField(note, { note = it }, label = { Text("Ghi chú của tôi") }, modifier = Modifier.fillMaxWidth())
                CategoryPicker(settings.categories, cat) { cat = it }
                TextButton(onClick = {
                    val edited = cat.trim().ifBlank { g.category }
                    google = g.copy(
                        myNote = note.trim().ifBlank { null },
                        category = edited,
                        categoryEdited = g.categoryEdited || edited != g.category,
                    ).also(vm::updateGoogle)
                    vm.toast("Đã lưu")
                }) { Text("Lưu ghi chú & loại", fontWeight = FontWeight.Bold) }
            }

            manual?.let { m ->
                item.note?.let { Text("Ghi chú: $it", color = C.Sub2) }
                Text(item.ratingText, color = C.Sub2)
                if (m.lat == null) OutlinedButton(onClick = { vm.setManualToCurrentLocation(m); onDismiss() }, modifier = Modifier.fillMaxWidth()) {
                    Text("Dùng vị trí hiện tại làm tọa độ", color = C.Text)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedButton(onClick = { editManual = true }) { Text("Sửa", color = C.Text) }
                    OutlinedButton(onClick = { confirmDelete = true }) { Text("Xóa", color = C.Accent) }
                }
            }
        }
    }

    if (editManual) manual?.let { ManualPlaceDialog(vm, it) { editManual = false; onDismiss() } }
    if (confirmDelete) manual?.let { m ->
        AlertDialog(
            onDismissRequest = { confirmDelete = false },
            title = { Text("Xóa ${m.name}?") },
            confirmButton = { TextButton(onClick = { vm.deleteManual(m); onDismiss() }) { Text("Xóa", color = C.Accent) } },
            dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text("Hủy") } },
        )
    }
}
