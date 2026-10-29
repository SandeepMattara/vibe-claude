package com.leicalook.app

import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Create
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leicalook.app.ui.AddScreen
import com.leicalook.app.ui.AppViewModel
import com.leicalook.app.ui.BatchScreen
import com.leicalook.app.ui.LeicaRed
import com.leicalook.app.ui.LeicaTheme
import com.leicalook.app.ui.LibraryScreen
import com.leicalook.app.ui.NameGroupDialog
import com.leicalook.app.ui.ScanScreen
import com.leicalook.app.ui.SettingsScreen
import com.leicalook.app.ui.StudioScreen

class MainActivity : ComponentActivity() {
    private val vm: AppViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(statusBarStyle = androidx.activity.SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = androidx.activity.SystemBarStyle.dark(android.graphics.Color.TRANSPARENT))
        setContent { LeicaTheme { Root(vm) } }
        handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        com.leicalook.app.ai.GeminiBridge.ensureEnabled(this)       // tự bật lại dịch vụ Trợ năng của app nếu có quyền và Android đã tắt nó
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(i: android.content.Intent?) {
        val uri = when (i?.action) {
            android.content.Intent.ACTION_VIEW -> i.data
            android.content.Intent.ACTION_SEND -> if (android.os.Build.VERSION.SDK_INT >= 33) i.getParcelableExtra(android.content.Intent.EXTRA_STREAM, android.net.Uri::class.java) else @Suppress("DEPRECATION") i.getParcelableExtra(android.content.Intent.EXTRA_STREAM)
            else -> null
        }
        if (uri != null) { if (i?.action == android.content.Intent.ACTION_SEND) vm.importShared(uri) else vm.loadPhoto(uri) }
    }
}

@Composable
private fun Root(vm: AppViewModel) {
    val ctx = androidx.compose.ui.platform.LocalContext.current
    var tab by remember { mutableIntStateOf(0) }
    var scanning by remember { mutableStateOf(false) }
    var batching by remember { mutableStateOf(false) }
    var guide by remember { mutableStateOf<Int?>(null) }
    var viewing by remember { mutableStateOf(false) }
    val snack = remember { SnackbarHostState() }

    val photoPicker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { it?.let(vm::loadPhoto) }
    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { it?.let(vm::loadPhoto) }
    val backupSaver = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        runCatching { ctx.contentResolver.openOutputStream(uri)!!.use { it.write(vm.backupText().toByteArray()) } }
            .onSuccess { vm.message = "Đã sao lưu bộ filter" }.onFailure { vm.message = "Sao lưu thất bại" }
    }
    val backupLoader = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        runCatching {
            val bytes = ctx.contentResolver.openInputStream(uri)!!.use { it.readNBytes(20_000_001) }
            require(bytes.size <= 20_000_000)
            vm.restoreText(bytes.toString(Charsets.UTF_8))
        }.onFailure { vm.message = "Không đọc được file sao lưu" }
    }

    LaunchedEffect(vm.message) { vm.message?.let { snack.showSnackbar(it); vm.message = null } }
    // giữ màn hình sáng khi đang xử lý hàng loạt / lưu ảnh
    val activity = ctx as? androidx.activity.ComponentActivity
    val busy = vm.saveProgress != null || vm.toonSaving != null || vm.batch?.finished == false
    LaunchedEffect(busy) {
        if (busy) activity?.window?.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        else activity?.window?.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    Box(Modifier.fillMaxSize()) {
        Scaffold(
            containerColor = MaterialTheme.colorScheme.background,
            snackbarHost = { SnackbarHost(snack) },
            bottomBar = {
                NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
                    val colors = NavigationBarItemDefaults.colors(selectedIconColor = Color.White, indicatorColor = LeicaRed, selectedTextColor = Color.White)
                    NavigationBarItem(tab == 0, { tab = 0 }, { Icon(Icons.Filled.Create, null) }, label = { Text("Chỉnh ảnh") }, colors = colors)
                    NavigationBarItem(tab == 1, { tab = 1 }, { Icon(Icons.Filled.Menu, null) }, label = { Text("Bộ lọc") }, colors = colors)
                    NavigationBarItem(tab == 2, { tab = 2 }, { Icon(Icons.Filled.Add, null) }, label = { Text("Thêm") }, colors = colors)
                    NavigationBarItem(tab == 3, { tab = 3 }, { Icon(Icons.Filled.Settings, null) }, label = { Text("Cài đặt") }, colors = colors)
                }
            },
        ) { pad ->
            Box(Modifier.padding(pad).statusBarsPadding()) {
                when (tab) {
                    0 -> StudioScreen(
                        vm,
                        pickPhoto = { photoPicker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) },
                        pickFile = { filePicker.launch(arrayOf("image/*")) },
                        openBatch = { batching = true },
                        openViewer = { vm.openViewer(); viewing = true },
                        openObject = { vm.openObjectTool() },
                        openToon = { vm.openToon() },
                        openAi = { vm.openAi() },
                    )
                    1 -> LibraryScreen(
                        vm,
                        onBackup = { backupSaver.launch("leicalook_filters.json") },
                        onRestore = { backupLoader.launch(arrayOf("application/json", "text/plain", "application/octet-stream")) },
                        onPick = { f -> vm.group = if (f.group in vm.store.groupsWithItems()) f.group else vm.group; vm.select(f); tab = 0 },
                    )
                    2 -> AddScreen(vm, openScan = { scanning = true })
                    3 -> SettingsScreen(vm, onGuide = { guide = it })
                }
            }
        }

        // logo thương hiệu góc trên trái (kiểu YouTube: khối đỏ có tam giác trắng + chữ), nằm dưới các màn hình phủ kín
        BrandLogo(Modifier.align(Alignment.TopStart).statusBarsPadding().padding(start = 16.dp, top = 8.dp))

        guide?.let { gi -> Box(Modifier.fillMaxSize()) { com.leicalook.app.ui.GuideScreen(gi, onClose = { guide = null }, onGoAdd = { guide = null; tab = 2 }) } }

        if (vm.objOpen) Box(Modifier.fillMaxSize()) { com.leicalook.app.ui.ObjectScreen(vm) { } }

        if (vm.toonOpen) Box(Modifier.fillMaxSize()) { com.leicalook.app.ui.ToonScreen(vm) }

        if (vm.aiOpen) Box(Modifier.fillMaxSize()) { com.leicalook.app.ui.AiScreen(vm) }

        if (viewing) Box(Modifier.fillMaxSize()) { com.leicalook.app.ui.ViewerScreen(vm) { viewing = false } }

        if (batching) Box(Modifier.fillMaxSize().background(Color(0xFF101010))) { BatchScreen(vm, vm.selected) { batching = false } }
        if (scanning) Box(Modifier.fillMaxSize()) {
            ScanScreen(
                onText = { text -> if (vm.offerCode(text)) { scanning = false; true } else { vm.message = "QR này không phải filter hợp lệ"; false } },
                onClose = { scanning = false },
            )
        }

        vm.working?.let {
            Box(Modifier.fillMaxSize().background(Color(0xAA000000)), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    CircularProgressIndicator(color = LeicaRed); Text(it, color = Color.White)
                }
            }
        }
    }

    vm.saveResult?.let { r ->
        val saved = r.saved
        AlertDialog(
            onDismissRequest = { vm.saveResult = null },
            title = { Text(if (saved != null) "Đã lưu ảnh ✓" else "Lưu ảnh thất bại") },
            text = {
                if (saved != null) Text(
                    "${saved.name}\n${saved.width} × ${saved.height} px · ${"%.1f".format(saved.bytes / 1048576f)} MB\n\n" +
                        "Tìm trong Thư viện → album “LeicaLook” (thư mục Pictures/LeicaLook), hoặc bấm “Xem ảnh”.\n" +
                        "Ảnh gốc không bị thay đổi.",
                ) else Text((r.error ?: "Lỗi không xác định") + "\n\nẢnh gốc không bị ảnh hưởng. Hãy thử lại; nếu ảnh rất lớn, thử đóng bớt app khác.")
            },
            confirmButton = {
                if (saved != null) TextButton(onClick = { openImage(ctx, saved.uri); vm.saveResult = null }) { Text("Xem ảnh", color = LeicaRed) }
                else TextButton(onClick = { vm.saveResult = null }) { Text("Đóng", color = LeicaRed) }
            },
            dismissButton = { if (saved != null) TextButton(onClick = { vm.saveResult = null }) { Text("Đóng") } },
        )
    }

    vm.pending?.let { p ->
        val summary = "Base ${com.leicalook.app.model.Base.label(p.params.base)} · Tone ${p.params.tone} · Color ${p.params.color} · Warmth ${p.params.warmth}"
        NameGroupDialog(
            title = "Thêm filter", initialName = p.name, note = listOfNotNull(p.note, summary).joinToString("\n"),
            groups = vm.store.allGroups(), initialGroup = p.defaultGroup,
            onDismiss = { vm.pending = null },
            onConfirm = { n, g -> vm.confirmImport(n, g); tab = 0 },
            rows = p.rows,
        )
    }
}

private fun openImage(ctx: android.content.Context, uri: android.net.Uri) {
    runCatching {
        ctx.startActivity(
            android.content.Intent(android.content.Intent.ACTION_VIEW).setDataAndType(uri, "image/*")
                .addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION or android.content.Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }
}

@Composable
private fun BrandLogo(modifier: Modifier = Modifier) {
    androidx.compose.foundation.layout.Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        // icon của app: chấm đỏ + hai vòng ống kính (cùng tỉ lệ với icon launcher)
        androidx.compose.foundation.Canvas(Modifier.size(24.dp)) {
            val r = size.minDimension / 2f
            val c = androidx.compose.ui.geometry.Offset(size.width / 2f, size.height / 2f)
            drawCircle(LeicaRed, r, c)
            val ring = androidx.compose.ui.graphics.drawscope.Stroke(width = r * 0.096f)
            drawCircle(Color(0xFFF2F2F2), r * 0.654f, c, style = ring)
            drawCircle(Color(0xFFF2F2F2), r * 0.308f, c, style = ring)
        }
        androidx.compose.foundation.layout.Spacer(Modifier.size(7.dp))
        Text(
            "hungdaica", color = Color(0xFFF2F2F2), fontWeight = androidx.compose.ui.text.font.FontWeight.ExtraBold,
            fontSize = 16.sp, letterSpacing = (-0.5).sp,
        )
    }
}
