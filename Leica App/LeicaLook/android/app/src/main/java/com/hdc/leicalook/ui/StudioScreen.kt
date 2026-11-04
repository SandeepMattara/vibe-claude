package com.hdc.leicalook.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hdc.leicalook.model.BW_FILTERS
import com.hdc.leicalook.model.Base
import com.hdc.leicalook.model.CG_ZONES
import com.hdc.leicalook.model.FilterItem
import com.hdc.leicalook.model.FilterParams
import com.hdc.leicalook.model.Groups
import com.hdc.leicalook.model.HSL_COLORS
import com.hdc.leicalook.model.LEVEL3
import com.hdc.leicalook.model.LEVEL4
import com.hdc.leicalook.model.PROFILES
import kotlin.math.roundToInt

@Composable
fun StudioScreen(vm: AppViewModel, pickPhoto: () -> Unit, pickFile: () -> Unit, openViewer: () -> Unit) {
    var tuning by remember { mutableStateOf(false) }
    var held by remember { mutableStateOf(false) }
    var saveDialog by remember { mutableStateOf(false) }
    val hasPhoto = vm.preview != null
    val params = vm.effectiveParams
    val screenH = LocalConfiguration.current.screenHeightDp

    Box(Modifier.fillMaxSize()) {
        Column(Modifier.fillMaxSize()) {
            // ---------------------------------------------------- xem trước
            Box(Modifier.weight(1f).fillMaxWidth().background(Color.Black), contentAlignment = Alignment.Center) {
                if (!hasPhoto) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.padding(24.dp)) {
                        Text("Leica Look", fontSize = 28.sp, color = Color.White)
                        Text(L("Chọn ảnh, chọn filter, lưu. Mọi thứ xử lý ngay trên máy."), color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
                        Button(onClick = pickPhoto) { Text(L("Chọn ảnh từ thư viện")) }
                        OutlinedButton(onClick = pickFile) { Text(L("Chọn từ file (giữ nguyên EXIF/GPS)")) }
                    }
                } else {
                    val img = if (held) vm.original else vm.preview
                    if (img != null) Image(
                        bitmap = img, contentDescription = null, contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxSize().pointerInput(Unit) {
                            detectTapGestures(onPress = { held = true; tryAwaitRelease(); held = false })
                        },
                    )
                    Row(Modifier.align(Alignment.TopStart).padding(10.dp)) {
                        Tag(if (held) L("Ảnh gốc").uppercase() else (if (vm.edit != null) "${vm.selected?.name ?: L("Tuỳ chỉnh")} *" else vm.selected?.name ?: L("Ảnh gốc")))
                    }
                    Row(Modifier.align(Alignment.TopEnd).padding(10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Tag(L("Giữ ảnh để xem gốc"), dim = true)
                        SmallBtn(L("Đổi ảnh"), pickPhoto)
                    }
                    SmallBtn(L("Xem toàn màn hình"), openViewer, Modifier.align(Alignment.BottomStart).padding(10.dp))
                }
                if (vm.loading) CircularProgressIndicator(color = LeicaRed)
            }

            // ---------------------------------------------------- điều khiển
            if (hasPhoto) {
                if (tuning && params != null) {
                    // bảng chỉnh chỉ cao tới khoảng nửa màn hình để còn thấy ảnh phía trên
                    TunePanel(vm, params, Modifier.height((screenH * 0.46f).dp), onDone = { tuning = false }, onSaveNew = { saveDialog = true })
                } else {
                    Column(Modifier.background(MaterialTheme.colorScheme.surface).padding(top = 6.dp, bottom = 4.dp)) {
                        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(L("Cường độ"), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Slider(
                                value = vm.intensity, onValueChange = vm::changeIntensity, enabled = vm.selectedId != null || vm.edit != null,
                                modifier = Modifier.weight(1f).padding(horizontal = 8.dp),
                                colors = SliderDefaults.colors(thumbColor = LeicaRed, activeTrackColor = LeicaRed),
                            )
                            Text("${(vm.intensity * 100).roundToInt()}%", style = MaterialTheme.typography.bodySmall, modifier = Modifier.width(40.dp))
                        }
                        Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                            OutlinedButton(
                                onClick = { tuning = true }, enabled = params != null, modifier = Modifier.weight(1.3f),
                                contentPadding = PaddingValues(horizontal = 8.dp, vertical = 8.dp),
                            ) { Text(L("Chỉnh lại"), maxLines = 1, softWrap = false) }
                            val fav = vm.selectedId?.let { vm.store.isFav(it) } == true
                            OutlinedButton(onClick = { vm.selectedId?.let(vm::toggleFav) }, enabled = vm.selectedId != null) {
                                Icon(Icons.Filled.Star, null, tint = if (fav) Gold else MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(18.dp))
                            }
                            Button(onClick = vm::saveCurrent, enabled = params != null && vm.saveProgress == null, modifier = Modifier.weight(1.2f), contentPadding = PaddingValues(horizontal = 8.dp, vertical = 8.dp)) { Text(L("Lưu ảnh"), maxLines = 1, softWrap = false) }
                        }
                        val groups = vm.store.groupsWithItems().let { listOf(it.first(), Groups.SUGGEST) + it.drop(1) }
                        LaunchedEffect(vm.store.state.user.size, vm.store.state.hidden.size) { vm.refreshSuggestions() }
                        LazyRow(contentPadding = PaddingValues(horizontal = 12.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            items(groups) { g -> FilterChip(selected = vm.group == g, onClick = { vm.group = g }, label = { Text(L(g)) }) }
                        }
                        val isSuggest = vm.group == Groups.SUGGEST
                        val items = if (isSuggest) vm.suggestions else vm.store.forGroup(vm.group)
                        LazyRow(contentPadding = PaddingValues(horizontal = 12.dp, vertical = 4.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            item { ThumbTile(L("Gốc"), vm.original, selected = vm.selectedId == null, fav = false, onClick = { vm.select(null) }) }
                            itemsIndexed(items, key = { _, it -> it.id }) { idx, f ->
                                LaunchedEffect(f.id) { vm.ensureThumb(f) }
                                ThumbTile(
                                    f.name, vm.thumbs[f.id], selected = vm.selectedId == f.id,
                                    fav = vm.store.isFav(f.id), onClick = { vm.select(f) }, onLong = { vm.toggleFav(f.id) },
                                    rank = if (isSuggest) idx + 1 else null,
                                )
                            }
                            if (items.isEmpty()) item {
                                Text(
                                    when {
                                        isSuggest && vm.suggesting -> L("Đang chấm điểm tất cả filter trên ảnh của bạn…")
                                        isSuggest -> L("Chưa có gợi ý.")
                                        vm.group == Groups.FAVORITES -> L("Chưa có filter yêu thích.\nNhấn giữ một filter hoặc bấm ★ để thêm.")
                                        else -> L("Nhóm trống.")
                                    },
                                    color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(16.dp),
                                )
                            }
                        }
                    }
                }
            }
        }

        vm.saveProgress?.let { pr ->
            Box(Modifier.fillMaxSize().background(Color(0xAA000000)).pointerInput(Unit) { detectTapGestures { } }, contentAlignment = Alignment.Center) {
                Column(Modifier.clip(RoundedCornerShape(16.dp)).background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(24.dp).width(260.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(L("Đang xử lý ảnh gốc…"), style = MaterialTheme.typography.titleSmall)
                    Text(L("Giữ nguyên độ phân giải, không resize."), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    LinearProgressIndicator(progress = { pr }, modifier = Modifier.fillMaxWidth().padding(top = 16.dp), color = LeicaRed)
                }
            }
        }
    }

    if (saveDialog) NameGroupDialog(
        title = L("Lưu thành filter mới"), initialName = (vm.selected?.name ?: "Filter") + " (" + L("chỉnh") + ")",
        groups = vm.store.allGroups(), initialGroup = vm.selected?.group?.takeIf { it in vm.store.allGroups() && vm.selected?.builtin == false } ?: Groups.MINE,
        onDismiss = { saveDialog = false },
        onConfirm = { n, g -> saveDialog = false; vm.saveEditedAsNew(n, g); tuning = false },
    )
}

@Composable
private fun Tag(text: String, dim: Boolean = false) {
    Text(
        text, color = Color.White.copy(alpha = if (dim) 0.7f else 1f), fontSize = 12.sp,
        modifier = Modifier.clip(RoundedCornerShape(50)).background(Color(0x99000000)).padding(horizontal = 10.dp, vertical = 5.dp),
    )
}

@Composable
private fun SmallBtn(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Text(
        text, color = Color.White, fontSize = 13.sp,
        modifier = modifier.clip(RoundedCornerShape(50)).background(Color(0xCC000000)).border(1.dp, Color(0x55FFFFFF), RoundedCornerShape(50))
            .clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 8.dp),
    )
}

@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun ThumbTile(name: String, bmp: ImageBitmap?, selected: Boolean, fav: Boolean, onClick: () -> Unit, onLong: (() -> Unit)? = null, rank: Int? = null) {
    Column(Modifier.width(84.dp).combinedClickable(onClick = onClick, onLongClick = onLong), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier.size(84.dp, 64.dp).clip(RoundedCornerShape(10.dp)).background(MaterialTheme.colorScheme.surfaceVariant)
                .border(if (selected) 2.dp else 0.dp, if (selected) LeicaRed else Color.Transparent, RoundedCornerShape(10.dp)),
        ) {
            if (bmp != null) Image(bmp, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
            if (fav) Icon(Icons.Filled.Star, null, tint = Gold, modifier = Modifier.align(Alignment.TopEnd).padding(3.dp).size(14.dp))
            if (rank != null) Text(
                "$rank", color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.Bold,
                modifier = Modifier.align(Alignment.TopStart).padding(4.dp).clip(CircleShape).background(if (rank <= 3) LeicaRed else Color(0xAA000000)).padding(horizontal = 6.dp, vertical = 1.dp),
            )
        }
        Text(
            name, fontSize = 11.sp, maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 13.sp,
            color = if (selected) Color.White else MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(top = 3.dp).height(28.dp),
        )
    }
}

/** Một mục có thể thu gọn/mở rộng trong bảng chỉnh. */
@Composable
private fun Sec(open: androidx.compose.runtime.snapshots.SnapshotStateList<String>, id: String, title: String, content: @Composable () -> Unit) {
    val isOpen = id in open
    Row(
        Modifier.fillMaxWidth().clickable { if (isOpen) open.remove(id) else open.add(id) }.padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(if (isOpen) "▾" else "▸", color = LeicaRed, modifier = Modifier.width(22.dp))
        Text(L(title), style = MaterialTheme.typography.titleSmall)
    }
    if (isOpen) content()
    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
}

/** Bảng chỉnh tinh thông số: chỉ cao tới nửa màn hình, từng mục thu gọn/mở rộng. */
@Composable
private fun TunePanel(vm: AppViewModel, p: FilterParams, modifier: Modifier, onDone: () -> Unit, onSaveNew: () -> Unit) {
    fun set(f: FilterParams.() -> FilterParams) = vm.changeEdit(p.f())
    val open = remember { androidx.compose.runtime.mutableStateListOf("basic") }
    Column(modifier.background(MaterialTheme.colorScheme.surface)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(L("Chỉnh lại"), style = MaterialTheme.typography.titleSmall, modifier = Modifier.weight(1f).padding(start = 8.dp))
            TextButton(onClick = vm::resetEdit, enabled = vm.edit != null) { Text(L("Đặt lại")) }
            TextButton(onClick = onSaveNew) { Text(L("Lưu mới"), color = LeicaRed) }
            TextButton(onClick = onDone) { Text(L("Xong")) }
        }
        HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
        Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 16.dp)) {
            Sec(open, "basic", "Cơ bản") {
                ChipChoice("Nền (Base)", Base.all.map { it.second }, Base.all.indexOfFirst { it.first == p.base }.coerceAtLeast(0)) { i -> set { copy(base = Base.all[i].first) } }
                LabeledSlider("Tone (tương phản)", p.tone, -100..100) { v -> set { copy(tone = v) } }
                if (!p.isBw) LabeledSlider("Color (độ rực)", p.color, -100..100) { v -> set { copy(color = v) } }
                LabeledSlider("Exposure", p.exposure, -30..30, display = { "%+.1f EV".format(it / 10f) }) { v -> set { copy(exposure = v) } }
                if (!p.isBw) LabeledSlider("Warmth (ấm/lạnh)", p.warmth, -100..100) { v -> set { copy(warmth = v) } }
                if (!p.isBw) LabeledSlider("Tint (xanh lá ↔ magenta)", p.tint, -100..100) { v -> set { copy(tint = v) } }
                if (!p.isBw) LabeledSlider("Hue offset", p.hue, -100..100) { v -> set { copy(hue = v) } }
                LabeledSlider("Highlights", p.highlights, -100..100) { v -> set { copy(highlights = v) } }
                LabeledSlider("Shadows", p.shadows, -100..100) { v -> set { copy(shadows = v) } }
                LabeledSlider("Whites", p.whites, -100..100) { v -> set { copy(whites = v) } }
                LabeledSlider("Blacks", p.blacks, -100..100) { v -> set { copy(blacks = v) } }
                LabeledSlider("Fade (matte)", p.fade, 0..100, display = { "$it" }) { v -> set { copy(fade = v) } }
                if (!p.isBw) LabeledSlider("Vibrance (độ rực)", p.vibrance, -100..100) { v -> set { copy(vibrance = v) } }
                if (!p.isBw) LabeledSlider("Saturation (độ bão hòa)", p.saturation, -100..100) { v -> set { copy(saturation = v) } }
            }
            Sec(open, "detail", "Chi tiết") {
                LabeledSlider("Sharpness", p.sharpness, -100..100) { v -> set { copy(sharpness = v) } }
                LabeledSlider("Texture", p.texture, -100..100) { v -> set { copy(texture = v) } }
                LabeledSlider("Clarity", p.clarity, -100..100) { v -> set { copy(clarity = v) } }
                LabeledSlider("Dehaze", p.dehaze, -100..100) { v -> set { copy(dehaze = v) } }
                LabeledSlider("Giảm nhiễu màu", p.denoise, 0..100, display = { "$it" }) { v -> set { copy(denoise = v) } }
            }
            Sec(open, "effects", "Hiệu ứng") {
                LabeledSlider("Vignette", p.vignette, -100..100) { v -> set { copy(vignette = v) } }
                ChipChoice("Grain (hạt phim)", LEVEL4, p.grain) { v -> set { copy(grain = v) } }
                ChipChoice("Aura light", LEVEL3, p.aura) { v -> set { copy(aura = v) } }
                ChipChoice("Halo", LEVEL3, p.halo) { v -> set { copy(halo = v) } }
                if (!p.isBw) {
                    ChipChoice("Warm boost", LEVEL3, p.warmBoost) { v -> set { copy(warmBoost = v) } }
                    ChipChoice("Cool boost", LEVEL3, p.coolBoost) { v -> set { copy(coolBoost = v) } }
                } else {
                    ChipChoice("Bộ lọc màu (như phim đen trắng)", BW_FILTERS, p.bwFilter) { v -> set { copy(bwFilter = v) } }
                }
                LabeledSlider("Sepia", p.sepia, 0..100, display = { "$it" }) { v -> set { copy(sepia = v) } }
                LabeledSlider("Split-toning", p.splitAmount, 0..100, display = { "$it" }) { v -> set { copy(splitAmount = v) } }
                if (p.splitAmount > 0) {
                    LabeledSlider("Màu vùng tối (°)", p.shadowHue, 0..359, display = { "$it°" }) { v -> set { copy(shadowHue = v) } }
                    LabeledSlider("Màu vùng sáng (°)", p.highlightHue, 0..359, display = { "$it°" }) { v -> set { copy(highlightHue = v) } }
                }
            }
            if (!p.isBw) Sec(open, "hsl", "Bộ pha màu (HSL)") {
                var ci by remember { mutableStateOf(1) }
                ChipChoice("Chọn màu", HSL_COLORS.mapIndexed { i, n -> L(n) + if (p.hsl[i * 3] != 0 || p.hsl[i * 3 + 1] != 0 || p.hsl[i * 3 + 2] != 0) " •" else "" }, ci) { ci = it }
                for ((j, nm) in listOf("Hue", "Saturation", "Luminance").withIndex()) {
                    LabeledSlider("${L(HSL_COLORS[ci])} · $nm", p.hsl[ci * 3 + j], -100..100) { v ->
                        set { copy(hsl = hsl.toMutableList().also { it[ci * 3 + j] = v }) }
                    }
                }
            }
            Sec(open, "cg", "Color Grading") {
                var zi by remember { mutableStateOf(0) }
                ChipChoice("Chọn vùng", CG_ZONES.mapIndexed { i, n -> L(n) + if (p.cg[i * 3 + 1] != 0 || p.cg[i * 3 + 2] != 0) " •" else "" }, zi) { zi = it }
                LabeledSlider("${L(CG_ZONES[zi])} · Hue", p.cg[zi * 3], 0..359, display = { "$it°" }) { v -> set { copy(cg = cg.toMutableList().also { l -> l[zi * 3] = v }) } }
                LabeledSlider("${L(CG_ZONES[zi])} · Saturation", p.cg[zi * 3 + 1], 0..100, display = { "$it" }) { v -> set { copy(cg = cg.toMutableList().also { l -> l[zi * 3 + 1] = v }) } }
                LabeledSlider("${L(CG_ZONES[zi])} · Luminance", p.cg[zi * 3 + 2], -100..100) { v -> set { copy(cg = cg.toMutableList().also { l -> l[zi * 3 + 2] = v }) } }
                LabeledSlider("Blending", p.cgBlend, 0..100, display = { "$it" }) { v -> set { copy(cgBlend = v) } }
                LabeledSlider("Balance", p.cgBalance, -100..100) { v -> set { copy(cgBalance = v) } }
            }
            Sec(open, "curve", "Đường cong") {
                CurveEditor(p.curves, vm.editEpoch) { c -> set { copy(curves = c) } }
            }
            Sec(open, "cal", "Calibration") {
                val names = listOf("Tint vùng tối", "Đỏ · Hue", "Đỏ · Saturation", "Xanh lá · Hue", "Xanh lá · Saturation", "Xanh dương · Hue", "Xanh dương · Saturation")
                for (i in names.indices) LabeledSlider(names[i], p.cal[i], -100..100) { v -> set { copy(cal = cal.toMutableList().also { l -> l[i] = v }) } }
            }
            Sec(open, "profile", "Profile màu") {
                ChipChoice("Profile màu (kiểu Adobe)", PROFILES, p.profile) { v -> set { copy(profile = v) } }
            }
        }
    }
}

/** Hộp thoại đặt tên + chọn nhóm có sẵn hoặc tạo nhóm mới khi lưu filter. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NameGroupDialog(
    title: String, initialName: String, groups: List<String>, initialGroup: String,
    onDismiss: () -> Unit, onConfirm: (String, String) -> Unit,
) {
    var name by remember { mutableStateOf(initialName) }
    val options = remember(groups, initialGroup) { (listOf(initialGroup) + groups).distinct() }
    var group by remember { mutableStateOf(initialGroup) }
    var creating by remember { mutableStateOf(false) }
    var newGroup by remember { mutableStateOf("") }
    val chosen = if (creating) newGroup.trim() else group
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(name, { name = it.take(40) }, label = { Text(L("Tên filter")) }, singleLine = true)
                Text(L("Nhóm"), style = MaterialTheme.typography.bodySmall)
                LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(options) { g -> FilterChip(selected = !creating && group == g, onClick = { creating = false; group = g }, label = { Text(L(g)) }) }
                    item { FilterChip(selected = creating, onClick = { creating = true }, label = { Text("＋ " + L("Nhóm mới")) }) }
                }
                if (creating) OutlinedTextField(newGroup, { newGroup = it.take(24) }, label = { Text(L("Tên nhóm mới")) }, singleLine = true)
            }
        },
        confirmButton = {
            TextButton(onClick = { onConfirm(name.ifBlank { "Filter" }, chosen.ifBlank { Groups.MINE }) }, enabled = !creating || newGroup.isNotBlank()) { Text(L("Lưu"), color = if (!creating || newGroup.isNotBlank()) LeicaRed else MaterialTheme.colorScheme.onSurfaceVariant) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(L("Huỷ")) } },
    )
}
