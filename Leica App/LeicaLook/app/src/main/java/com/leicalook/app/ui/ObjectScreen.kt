package com.leicalook.app.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leicalook.app.obj.Face
import com.leicalook.app.obj.FabricColors
import com.leicalook.app.obj.FabricOp
import com.leicalook.app.obj.FabricPreset
import com.leicalook.app.obj.FabricSpec
import com.leicalook.app.obj.FabricStyle
import com.leicalook.app.obj.FABRIC_PRESETS
import com.leicalook.app.obj.GlassFrame
import com.leicalook.app.obj.GlassSpec
import com.leicalook.app.obj.GlassStyle
import com.leicalook.app.obj.GlassTint
import com.leicalook.app.obj.GlassesOp
import com.leicalook.app.obj.ObjOp
import com.leicalook.app.obj.Part
import com.leicalook.app.obj.RecolorOp
import kotlinx.coroutines.delay
import kotlin.math.hypot
import kotlin.math.min

private val SWATCHES = listOf(
    "Đỏ" to 355, "Cam" to 25, "Vàng" to 50, "Xanh lá" to 120, "Ngọc" to 172, "Xanh dương" to 215, "Tím" to 275, "Hồng" to 322,
)

/** Công cụ đối tượng: chạm để tách → đổi màu / xoá / thêm kính; mọi chỉnh sửa đều khôi phục được. */
@Composable
fun ObjectScreen(vm: AppViewModel, onClose: () -> Unit) {
    val ctl = vm.objCtl
    BackHandler { vm.closeObjectTool(); onClose() }
    val zoom = remember { ZoomState() }
    var tool by remember { mutableIntStateOf(0) }          // 0 đổi màu, 1 chất liệu, 2 kính
    var viewMode by remember { mutableStateOf(false) }       // đang "Xem": ẩn mọi dấu chọn (vòng tròn, chấm, khung viền)
    val selMode = 0                                        // luôn chọn đối tượng MỚI, bỏ vùng chọn cũ
    var touched by remember { mutableStateOf(false) }      // người dùng đã chỉnh màu cho vùng chọn hiện tại

    // đổi màu
    var colorize by remember { mutableStateOf(true) }
    var hue by remember { mutableIntStateOf(215) }
    var sat by remember { mutableIntStateOf(0) }
    var light by remember { mutableIntStateOf(0) }
    var swatchName by remember { mutableStateOf("Xanh dương") }
    // chất liệu (áo/quần)
    var fabric by remember { mutableStateOf(FABRIC_PRESETS[0].spec) }
    var fabricName by remember { mutableStateOf(FABRIC_PRESETS[0].name) }
    var touchedFab by remember { mutableStateOf(false) }
    // kính
    var spec by remember { mutableStateOf(GlassSpec()) }
    var pickedFaces by remember { mutableStateOf(setOf<Int>()) }

    val sel = ctl.selection
    val display = ctl.display

    // xem trước đổi màu trực tiếp khi chỉnh
    // vùng chọn mới -> chưa chỉnh màu; chỉ xem trước khi người dùng thật sự chỉnh màu (tránh áp màu cũ lên đối tượng mới)
    LaunchedEffect(sel) { touched = false; touchedFab = false }
    LaunchedEffect(tool, sel, touched, colorize, hue, sat, light) {
        if (tool == 0 && sel != null && touched) { delay(80); vm.objPreviewRecolor(if (colorize) swatchName else "Xoay màu", colorize, hue, sat, light) }
        else if (tool == 0) vm.objDropPreview()
    }
    LaunchedEffect(tool, sel, touchedFab, fabric) {
        if (tool == 1 && sel != null && touchedFab) { delay(120); vm.objPreviewFabric(fabricName, fabric) }
    }
    LaunchedEffect(spec) { viewMode = false }
    LaunchedEffect(tool, spec, pickedFaces, ctl.faces) {
        if (tool == 2) { delay(80); vm.objPreviewGlasses(ctl.faces.filterIndexed { i, _ -> i in pickedFaces }, spec) }
    }
    LaunchedEffect(tool) {
        if (tool == 2) vm.objDetectFaces()
    }
    LaunchedEffect(ctl.faces) { if (ctl.faces.size == 1) pickedFaces = setOf(0) }

    Surface(Modifier.fillMaxSize(), color = Color(0xFF0B0B0B), contentColor = Color.White) {
        Column(Modifier.fillMaxSize().statusBarsPadding()) {
            // ---- thanh trên
            Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = { vm.closeObjectTool(); onClose() }) { Text("✓ Xong", color = LeicaRed, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold) }
                Text("Đối tượng", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                TextButton(onClick = { viewMode = true; vm.objFinishView() }) { Text("Xem", color = Color.White) }
                TextButton(onClick = { vm.objUndo() }, enabled = vm.objEdits.ops.isNotEmpty()) { Text("Hoàn tác") }
            }

            // ---- ảnh
            Box(Modifier.weight(1f).fillMaxWidth().background(Color.Black), contentAlignment = Alignment.Center) {
                if (display != null) {
                    ZoomableImage(
                        display, zoom,
                        onTap = { bx, by ->
                            val bw = zoom.box.width.toFloat(); val bh = zoom.box.height.toFloat()
                            val iw = ctl.width.toFloat(); val ih = ctl.height.toFloat()
                            viewMode = false
                            if (iw > 0 && bw > 0) {
                                val f = min(bw / iw, bh / ih)
                                val nx = (bx * bw - (bw - iw * f) / 2f) / f / iw
                                val ny = (by * bh - (bh - ih * f) / 2f) / f / ih
                                if (nx in 0f..1f && ny in 0f..1f) {
                                    if (tool == 2) {
                                        // chạm chọn khuôn mặt gần nhất
                                        val idx = ctl.faces.indices.minByOrNull { i -> val c = ctl.faces[i]; hypot((c.rx + c.lx) / 2f - nx, (c.ry + c.ly) / 2f - ny) }
                                        if (idx != null) pickedFaces = if (idx in pickedFaces) pickedFaces - idx else pickedFaces + idx
                                    } else vm.objTap(nx, ny, selMode)
                                }
                            }
                        },
                        overlay = {
                            // khung viền của đối tượng đang chọn
                            if (tool != 2) ctl.overlay?.let { Image(it, null, contentScale = ContentScale.Fit, modifier = Modifier.fillMaxSize()) }
                            Canvas(Modifier.fillMaxSize()) {
                                val iw = ctl.width.toFloat(); val ih = ctl.height.toFloat()
                                if (iw <= 0 || viewMode) return@Canvas
                                val f = min(size.width / iw, size.height / ih)
                                val ox = (size.width - iw * f) / 2f; val oy = (size.height - ih * f) / 2f
                                if (tool != 2) ctl.marks.forEach { (mx, my) ->
                                    val c = Offset(ox + mx * iw * f, oy + my * ih * f)
                                    drawCircle(Color.White, 9f, c); drawCircle(Color(0xFFE2001A), 6f, c)
                                } else ctl.faces.forEachIndexed { i, fc ->
                                    val c = Offset(ox + (fc.rx + fc.lx) / 2f * iw * f, oy + (fc.ry + fc.ly) / 2f * ih * f)
                                    val r = hypot((fc.lx - fc.rx) * iw, (fc.ly - fc.ry) * ih) * f * 0.9f
                                    drawCircle(if (i in pickedFaces) Color(0xFFE2001A) else Color(0x99FFFFFF), r, c, style = androidx.compose.ui.graphics.drawscope.Stroke(width = 3f))
                                }
                            }
                        },
                    )
                } else CircularProgressIndicator(color = LeicaRed)

                if (display != null && sel == null && ctl.marks.isEmpty() && vm.objEdits.ops.isEmpty() && tool != 2)
                    Text("Chạm vào đối tượng bất kỳ trong ảnh, hoặc chọn nhanh: Áo, Tóc, Da, Trời…", color = Color.White, fontSize = 12.sp,
                        modifier = Modifier.align(Alignment.TopCenter).padding(10.dp).clip(RoundedCornerShape(50)).background(Color(0xAA000000)).padding(horizontal = 12.dp, vertical = 6.dp))
                if (ctl.lastMs.isNotEmpty()) Text(ctl.lastMs, color = Color(0xAAFFFFFF), fontSize = 10.sp, modifier = Modifier.align(Alignment.BottomStart).padding(6.dp))

                ctl.busy?.let {
                    Column(Modifier.align(Alignment.Center).clip(RoundedCornerShape(14.dp)).background(Color(0xDD000000)).padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        CircularProgressIndicator(color = LeicaRed); Text(it, fontSize = 13.sp)
                    }
                }
                if (ctl.installing) Column(Modifier.align(Alignment.Center).clip(RoundedCornerShape(14.dp)).background(Color(0xEE000000)).padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Đang cài các model AI (chỉ lần đầu)", fontSize = 13.sp)
                    LinearProgressIndicator(progress = { ctl.installProgress }, color = LeicaRed, modifier = Modifier.fillMaxWidth(0.7f))
                }
            }

            // ---- bảng điều khiển
            Column(
                Modifier.fillMaxWidth().heightIn(max = 400.dp).background(MaterialTheme.colorScheme.surface).navigationBarsPadding()
                    .verticalScroll(rememberScrollState()).padding(bottom = 8.dp),
            ) {
                // chọn nhanh + chế độ chạm
                Row(Modifier.padding(horizontal = 10.dp, vertical = 2.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Chạm vào đối tượng, hoặc chọn nhanh:", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                    TextButton(onClick = { vm.objClearSelection() }, enabled = sel != null || ctl.marks.isNotEmpty()) { Text("Bỏ chọn", maxLines = 1, softWrap = false) }
                }
                LazyRow(contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 10.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    items(Part.entries.toList()) { p -> FilterChip(false, { viewMode = false; vm.objPickPart(p, selMode) }, label = { Text(p.label) }) }
                }
                Text(
                    if (sel != null) "Đang chọn 1 đối tượng. Chạm đối tượng khác để chọn tiếp (màu đã chỉnh được giữ lại)." else "Chưa chọn vùng nào.",
                    fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp),
                )

                // tab công cụ
                Row(Modifier.padding(horizontal = 10.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    listOf("Đổi màu", "Chất liệu", "Thêm kính").forEachIndexed { i, t -> FilterChip(tool == i, { viewMode = false; vm.objCommitPending(); tool = i }, label = { Text(t) }) }
                }

                Column(Modifier.padding(horizontal = 14.dp, vertical = 6.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    when (tool) {
                        0 -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                FilterChip(colorize, { touched = true; colorize = true; hue = SWATCHES.firstOrNull { it.first == swatchName }?.second ?: hue }, label = { Text("Tô màu mới") })
                                FilterChip(!colorize, { touched = true; colorize = false; hue = 0 }, label = { Text("Xoay màu gốc") })
                            }
                            if (colorize) {
                                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 6.dp)) {
                                    items(SWATCHES) { (n, hv) ->
                                        val c = Color.hsv(hv.toFloat(), 0.85f, 0.95f)
                                        Box(Modifier.size(34.dp).clip(CircleShape).background(c).border(if (swatchName == n) 3.dp else 1.dp, if (swatchName == n) Color.White else Color(0x66FFFFFF), CircleShape)
                                            .clickable { touched = true; swatchName = n; hue = hv; if (sat <= -100) sat = 0 })
                                    }
                                    item { Swatch("Đen", Color(0xFF111111), swatchName == "Đen") { touched = true; swatchName = "Đen"; sat = -100; light = -70 } }
                                    item { Swatch("Xám", Color(0xFF888888), swatchName == "Xám") { touched = true; swatchName = "Xám"; sat = -100; light = 0 } }
                                    item { Swatch("Trắng", Color(0xFFF2F2F2), swatchName == "Trắng") { touched = true; swatchName = "Trắng"; sat = -100; light = 70 } }
                                }
                                LabeledSlider("Sắc màu (Hue)", hue.coerceIn(0, 359), 0..359, display = { "$it°" }) { touched = true; hue = it }
                            } else LabeledSlider("Xoay màu", hue, -180..180, display = { "$it°" }) { touched = true; hue = it }
                            LabeledSlider("Độ đậm màu", sat, -100..100) { touched = true; sat = it }
                            LabeledSlider("Độ sáng", light, -100..100) { touched = true; light = it }
                            Button(onClick = { vm.objCommitRecolor(if (colorize) swatchName else "Xoay màu", colorize, hue, sat, light) }, enabled = sel != null, modifier = Modifier.fillMaxWidth()) { Text("Áp dụng đổi màu") }
                        }
                        1 -> {
                            Text("Đổi chất liệu/hoạ tiết áo hoặc quần đang chọn (giữ nguyên dáng, nếp vải và bóng đổ). Chọn Áo hoặc Quần/váy ở trên rồi chọn kiểu.", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Text("Kiểu có sẵn", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(top = 4.dp))
                            LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                items(FABRIC_PRESETS) { pr -> FilterChip(fabricName == pr.name && fabric == pr.spec, { touchedFab = true; fabric = pr.spec; fabricName = pr.name }, label = { Text(pr.name) }) }
                            }
                            Text("Chất liệu", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(top = 4.dp))
                            LazyRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                items(FabricStyle.entries.toList()) { st -> FilterChip(fabric.style == st, { touchedFab = true; fabric = fabric.copy(style = st); fabricName = st.label }, label = { Text(st.label) }) }
                            }
                            Text(if (fabric.style.usesB) "Màu nền" else "Màu", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(top = 4.dp))
                            ColorRow(fabric.colorA) { touchedFab = true; fabric = fabric.copy(colorA = it, colorB = if (fabric.style.usesB) fabric.colorB else it) }
                            if (fabric.style.usesB) {
                                Text("Màu hoạ tiết", style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(top = 4.dp))
                                ColorRow(fabric.colorB) { touchedFab = true; fabric = fabric.copy(colorB = it) }
                            }
                            LabeledSlider("Cỡ hoạ tiết", fabric.scale, 40..260, display = { "$it%" }) { touchedFab = true; fabric = fabric.copy(scale = it) }
                            LabeledSlider("Độ phủ", fabric.strength, 20..100, display = { "$it%" }) { touchedFab = true; fabric = fabric.copy(strength = it) }
                            Text("Lưu ý: chỉ đổi chất liệu/màu; hình dáng áo không thay đổi (không thể biến áo thành đầm).", fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        else -> {
                            if (!ctl.facesChecked) Text("Đang tìm khuôn mặt…", fontSize = 12.sp)
                            else if (ctl.faces.isEmpty()) Text("Không tìm thấy khuôn mặt nào trong ảnh.", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            else {
                                Text("Chạm vào khuôn mặt (vòng tròn) để chọn / bỏ chọn người cần đeo kính.", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                ChipChoice("Kiểu kính", GlassStyle.names, spec.style) { spec = spec.copy(style = it) }
                                if (spec.style == 5) Text("Thug Life: kính đen kiểu pixel, tự đổ bóng sáng; chỉnh Kích thước và Dịch lên/xuống cho vừa mặt.", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                ChipChoice("Màu gọng", GlassFrame.names, spec.frame) { spec = spec.copy(frame = it) }
                                ChipChoice("Màu tròng", GlassTint.names, spec.tint) { spec = spec.copy(tint = it) }
                                LabeledSlider("Độ đậm tròng", spec.lensAlpha, 0..90, display = { "$it%" }) { spec = spec.copy(lensAlpha = it) }
                                LabeledSlider("Kích thước", spec.size, 70..200, display = { "$it%" }) { spec = spec.copy(size = it) }
                                LabeledSlider("Dịch lên/xuống", spec.lift, -40..40) { spec = spec.copy(lift = it) }
                                Button(onClick = { vm.objCommitGlasses(ctl.faces.filterIndexed { i, _ -> i in pickedFaces }, spec); pickedFaces = emptySet(); viewMode = true }, enabled = pickedFaces.isNotEmpty(), modifier = Modifier.fillMaxWidth()) { Text("Thêm kính") }
                            }
                        }
                    }
                }

                // danh sách chỉnh sửa đã áp dụng (khôi phục)
                val ops = vm.objEdits.ops.toList()
                if (ops.isNotEmpty()) {
                    Row(Modifier.padding(horizontal = 12.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("Đã chỉnh (${ops.size}) — chạm để tắt/bật, ✕ để khôi phục", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                        TextButton(onClick = { vm.objRestoreAll() }) { Text("Khôi phục tất cả") }
                    }
                    LazyRow(contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 10.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        items(ops) { op ->
                            val kind = when (op) { is RecolorOp -> "Màu"; is FabricOp -> "Chất liệu"; is GlassesOp -> "Kính" }
                            Row(
                                Modifier.clip(RoundedCornerShape(50)).background(if (op.enabled) Color(0xFF3A1A1E) else Color(0xFF2A2A2A)).padding(start = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text("$kind: ${op.label}", fontSize = 13.sp, color = if (op.enabled) Color.White else Color(0xFF888888), modifier = Modifier.clickable { vm.objToggle(op.id) }.padding(vertical = 8.dp))
                                Text("  ✕  ", color = LeicaRed, modifier = Modifier.clickable { vm.objRemoveOp(op.id) }.padding(vertical = 8.dp))
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun Swatch(name: String, color: Color, selected: Boolean, onClick: () -> Unit) {
    Box(Modifier.size(34.dp).clip(CircleShape).background(color).border(if (selected) 3.dp else 1.dp, if (selected) Color.White else Color(0x66FFFFFF), CircleShape).clickable(onClick = onClick))
}

@Composable
private fun ColorRow(selected: Int, onPick: (Int) -> Unit) {
    LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(vertical = 4.dp)) {
        items(FabricColors.colors.toList()) { col ->
            Box(Modifier.size(32.dp).clip(CircleShape).background(Color(col)).border(if (selected == col) 3.dp else 1.dp, if (selected == col) Color.White else Color(0x66FFFFFF), CircleShape).clickable { onPick(col) })
        }
    }
}
