package com.leicalook.app.ui

import android.Manifest
import android.content.pm.PackageManager
import android.util.Size
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.zxing.PlanarYUVLuminanceSource
import com.leicalook.app.analyze.QrTools
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

@Composable
fun AddScreen(vm: AppViewModel, openScan: () -> Unit) {
    var code by remember { mutableStateOf("") }
    val pickQrImage = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { it?.let(vm::recognizeImage) }
    val pickLr = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { it?.let(vm::importLightroom) }
    val ctx = LocalContext.current
    var shotUri by remember { mutableStateOf<android.net.Uri?>(null) }
    val takePhoto = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> shotUri?.let { if (ok) vm.importLightroom(it) }; shotUri = null }
    fun launchShot() {
        val f = java.io.File(ctx.cacheDir, "shots").apply { mkdirs() }.let { java.io.File(it, "lr_${System.nanoTime()}.jpg") }
        val u = androidx.core.content.FileProvider.getUriForFile(ctx, "com.leicalook.app.fileprovider", f)
        shotUri = u; takePhoto.launch(u)
    }
    val camPerm = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { if (it) launchShot() else vm.message = "Cần quyền Camera để chụp bảng thông số" }
    val pickSamples = rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(30)) { if (it.isNotEmpty()) vm.estimateFrom(it) }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text("Thêm filter", style = MaterialTheme.typography.titleLarge)

        ActionCard(
            "Quét mã QR bằng camera",
            "Hướng camera vào QR trên thẻ filter (vivo hoặc Leica Look) để thêm ngay.",
            "Mở camera", openScan,
        )
        ActionCard(
            "Nhận diện từ ảnh",
            "Chọn ảnh thẻ filter / ảnh chứa QR trong máy. Nếu không có QR, app sẽ phân tích màu ảnh để tạo filter gần giống.",
            "Chọn ảnh",
        ) { pickQrImage.launch(androidx.activity.result.PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
        ActionCard(
            "Tạo filter từ nhiều ảnh mẫu",
            "Chọn 1 hoặc nhiều ảnh cùng một kiểu filter. Càng nhiều ảnh (nội dung khác nhau), kết quả càng gần đúng.",
            "Chọn các ảnh mẫu",
        ) { pickSamples.launch(androidx.activity.result.PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }

        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text("Từ thông số Lightroom", style = MaterialTheme.typography.titleMedium)
            Text("Chụp hoặc chọn ảnh bảng “Chỉnh sửa” của Lightroom (Vùng sáng, Vùng tối, Độ rực màu, Bộ pha màu…). App đọc chữ ngay trên máy và tạo filter gần giống.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(onClick = { pickLr.launch(androidx.activity.result.PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }) { Text("Chọn ảnh") }
                OutlinedButton(onClick = {
                    if (ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) launchShot() else camPerm.launch(Manifest.permission.CAMERA)
                }) { Text("Chụp ảnh") }
            }
        }

        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Nhập mã", style = MaterialTheme.typography.titleMedium)
            Text("Dán mã dạng #EAcAET8A…# của vivo hoặc mã/đường dẫn từ QR.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            OutlinedTextField(code, { code = it.take(2000) }, modifier = Modifier.fillMaxWidth(), label = { Text("Mã filter") }, maxLines = 3)
            Row(horizontalArrangement = Arrangement.End, modifier = Modifier.fillMaxWidth()) {
                Button(onClick = {
                    if (vm.offerCode(code)) code = "" else vm.message = "Mã không hợp lệ"
                }, enabled = code.isNotBlank()) { Text("Thêm") }
            }
        }
    }
}

@Composable
private fun ActionCard(title: String, desc: String, button: String, onClick: () -> Unit) {
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(MaterialTheme.colorScheme.surfaceContainerHigh).padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(title, style = MaterialTheme.typography.titleMedium)
        Text(desc, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        OutlinedButton(onClick = onClick) { Text(button) }
    }
}

@Composable
fun ScanScreen(onText: (String) -> Boolean, onClose: () -> Unit) {
    val ctx = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    BackHandler(onBack = onClose)
    var granted by remember { mutableStateOf(ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted = it }
    LaunchedEffect(Unit) { if (!granted) launcher.launch(Manifest.permission.CAMERA) }
    val executor = remember { Executors.newSingleThreadExecutor() }
    val done = remember { AtomicBoolean(false) }
    var camera by remember { mutableStateOf<androidx.camera.core.Camera?>(null) }
    var zoom by remember { mutableStateOf(1f) }
    var torch by remember { mutableStateOf(false) }
    DisposableEffect(Unit) { onDispose { executor.shutdown() } }
    LaunchedEffect(camera, zoom) { camera?.cameraControl?.setZoomRatio(zoom) }
    LaunchedEffect(camera, torch) { camera?.cameraControl?.enableTorch(torch) }

    Box(Modifier.fillMaxSize().background(Color.Black)) {
        if (granted) {
            AndroidView(modifier = Modifier.fillMaxSize(), factory = { c ->
                val pv = PreviewView(c)
                val future = ProcessCameraProvider.getInstance(c)
                future.addListener({
                    val provider = future.get()
                    val preview = Preview.Builder().build().also { it.surfaceProvider = pv.surfaceProvider }
                    val analysis = ImageAnalysis.Builder()
                        .setResolutionSelector(ResolutionSelector.Builder().setResolutionStrategy(
                            ResolutionStrategy(Size(1920, 1080), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER)).build())
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).build()
                    analysis.setAnalyzer(executor) { img -> analyze(img, done) { text -> ContextCompat.getMainExecutor(c).execute { if (!onText(text)) android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({ done.set(false) }, 1500) } } }
                    provider.unbindAll()
                    camera = provider.bindToLifecycle(lifecycleOwner, CameraSelector.DEFAULT_BACK_CAMERA, preview, analysis)
                }, ContextCompat.getMainExecutor(c))
                pv
            })
            Column(Modifier.align(Alignment.BottomCenter).padding(bottom = 96.dp, start = 24.dp, end = 24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Hướng camera vào mã QR. Chạm màn hình để lấy nét; nếu QR nhỏ/dày hãy zoom hoặc đưa xa hơn một chút.", color = Color.White, style = MaterialTheme.typography.bodySmall, modifier = Modifier.clip(RoundedCornerShape(12.dp)).background(Color(0x99000000)).padding(horizontal = 14.dp, vertical = 8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    for (z in listOf(1f, 2f, 3f)) {
                        Text("${z.toInt()}x", color = if (zoom == z) Color.White else Color(0xFFCCCCCC),
                            modifier = Modifier.clip(RoundedCornerShape(50)).background(if (zoom == z) LeicaRed else Color(0x99000000)).clickable { zoom = z }.padding(horizontal = 16.dp, vertical = 8.dp))
                    }
                    Text(if (torch) "Tắt đèn" else "Bật đèn", color = Color.White,
                        modifier = Modifier.clip(RoundedCornerShape(50)).background(if (torch) LeicaRed else Color(0x99000000)).clickable { torch = !torch }.padding(horizontal = 16.dp, vertical = 8.dp))
                }
            }
        } else {
            Column(Modifier.align(Alignment.Center).padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Cần quyền Camera để quét QR. Ảnh camera chỉ xử lý trên máy, không lưu, không gửi đi đâu.", color = Color.White)
                Button(onClick = { launcher.launch(Manifest.permission.CAMERA) }) { Text("Cấp quyền") }
            }
        }
        TextButton(onClick = onClose, modifier = Modifier.align(Alignment.TopStart).padding(8.dp).statusBarsPadding()) { Text("← Quay lại", color = Color.White) }
    }
}

private fun analyze(image: ImageProxy, done: AtomicBoolean, onFound: (String) -> Unit) {
    try {
        if (done.get()) return
        val plane = image.planes[0]
        val buf = plane.buffer; val rowStride = plane.rowStride
        val w = image.width; val h = image.height
        val data = ByteArray(w * h)
        for (row in 0 until h) { buf.position(row * rowStride); buf.get(data, row * w, w) }
        val src = PlanarYUVLuminanceSource(data, w, h, 0, 0, w, h, false)
        // QR thường (tối trên sáng) -> QR đảo màu (sáng trên tối, như thẻ vivo) -> vùng giữa phóng to
        val text = QrTools.decodeLuminance(src)
            ?: QrTools.decodeLuminance(src.invert())
            ?: run {
                val cw = w * 3 / 5; val ch = h * 3 / 5
                val crop = PlanarYUVLuminanceSource(data, w, h, (w - cw) / 2, (h - ch) / 2, cw, ch, false)
                QrTools.decodeLuminance(crop) ?: QrTools.decodeLuminance(crop.invert())
            }
        if (text != null && done.compareAndSet(false, true)) onFound(text)
    } catch (_: Throwable) {
    } finally { image.close() }
}
