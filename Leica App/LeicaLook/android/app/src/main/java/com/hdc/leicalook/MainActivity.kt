package com.hdc.leicalook

import android.app.Activity
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Create
import androidx.compose.material.icons.filled.Menu
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hdc.leicalook.ads.AdBannerBar
import com.hdc.leicalook.ads.Ads
import com.hdc.leicalook.ui.AppViewModel
import com.hdc.leicalook.ui.L
import com.hdc.leicalook.ui.LeicaRed
import com.hdc.leicalook.ui.LeicaTheme
import com.hdc.leicalook.ui.LibraryScreen
import com.hdc.leicalook.ui.Lp
import com.hdc.leicalook.ui.SettingsScreen
import com.hdc.leicalook.ui.StudioScreen
import com.hdc.leicalook.ui.ViewerScreen

class MainActivity : ComponentActivity() {
    private val vm: AppViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = androidx.activity.SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = androidx.activity.SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        Ads.init(this)
        setContent { LeicaTheme { Root(vm) } }
        Ads.start(this)
        handleIntent(intent)
    }

    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(i: android.content.Intent?) {
        val uri = when (i?.action) {
            android.content.Intent.ACTION_VIEW -> i.data
            android.content.Intent.ACTION_SEND ->
                if (android.os.Build.VERSION.SDK_INT >= 33) i.getParcelableExtra(android.content.Intent.EXTRA_STREAM, android.net.Uri::class.java)
                else @Suppress("DEPRECATION") i.getParcelableExtra(android.content.Intent.EXTRA_STREAM)
            else -> null
        }
        if (uri != null) vm.loadPhoto(uri)
    }
}

@Composable
private fun Root(vm: AppViewModel) {
    val ctx = LocalContext.current
    var tab by remember { mutableIntStateOf(0) }
    var viewing by remember { mutableStateOf(false) }
    var settings by remember { mutableStateOf(false) }
    val snack = remember { SnackbarHostState() }

    val photoPicker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { it?.let(vm::loadPhoto) }
    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { it?.let(vm::loadPhoto) }
    val backupSaver = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        runCatching { ctx.contentResolver.openOutputStream(uri)!!.use { it.write(vm.backupText().toByteArray()) } }
            .onSuccess { vm.message = L("Đã sao lưu bộ filter") }.onFailure { vm.message = L("Sao lưu thất bại") }
    }
    val backupLoader = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        runCatching {
            val bytes = ctx.contentResolver.openInputStream(uri)!!.use { it.readNBytes(20_000_001) }
            require(bytes.size <= 20_000_000)
            vm.restoreText(bytes.toString(Charsets.UTF_8))
        }.onFailure { vm.message = L("Không đọc được file sao lưu") }
    }

    LaunchedEffect(vm.message) { vm.message?.let { snack.showSnackbar(it); vm.message = null } }

    Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
        Column(Modifier.fillMaxSize()) {
            TopBar(if (tab == 0) L("Ảnh") else L("Bộ lọc"), onSettings = { settings = true })
            Box(Modifier.weight(1f)) {
                when (tab) {
                    0 -> StudioScreen(
                        vm,
                        pickPhoto = { photoPicker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) },
                        pickFile = { filePicker.launch(arrayOf("image/*")) },
                        openViewer = { vm.openViewer(); viewing = true },
                    )
                    1 -> LibraryScreen(vm, goStudio = { tab = 0 })
                }
                SnackbarHost(snack, Modifier.align(Alignment.BottomCenter))
            }
            AdBannerBar()
            NavigationBar(containerColor = MaterialTheme.colorScheme.surface) {
                val colors = NavigationBarItemDefaults.colors(selectedIconColor = Color.White, indicatorColor = LeicaRed, selectedTextColor = Color.White)
                NavigationBarItem(tab == 0, { tab = 0 }, { Icon(Icons.Filled.Create, null) }, label = { Text(L("Ảnh")) }, colors = colors)
                NavigationBarItem(tab == 1, { tab = 1 }, { Icon(Icons.Filled.Menu, null) }, label = { Text(L("Bộ lọc")) }, colors = colors)
            }
        }

        if (viewing) Box(Modifier.fillMaxSize()) { ViewerScreen(vm) { viewing = false } }
        if (settings) SettingsScreen(vm, onBackup = { backupSaver.launch("leicalook_filters.json") }, onRestore = {
            backupLoader.launch(arrayOf("application/json", "text/plain", "application/octet-stream"))
        }, onClose = { settings = false })
    }

    // ---- đã lưu ảnh
    vm.saveResult?.let { r ->
        val saved = r.saved
        val close = { vm.saveResult = null; if (saved != null) Ads.showIfDue() }
        AlertDialog(
            onDismissRequest = close,
            title = { Text(if (saved != null) L("Đã lưu ảnh ✓") else L("Lưu ảnh thất bại")) },
            text = {
                if (saved != null) Text("${saved.name}\n${saved.width} × ${saved.height} px · ${"%.1f".format(saved.bytes / 1048576f)} MB\n\n" +
                    L("Ảnh được lưu vào Thư viện, album “LeicaLook” (Pictures/LeicaLook). Ảnh gốc không bị thay đổi."))
                else Text((r.error ?: "?") + "\n\n" + L("Ảnh gốc không bị ảnh hưởng. Hãy thử lại; nếu ảnh rất lớn, thử đóng bớt app khác."))
            },
            confirmButton = {
                if (saved != null) TextButton(onClick = { openImage(ctx, saved.uri); close() }) { Text(L("Xem ảnh"), color = LeicaRed) }
                else TextButton(onClick = close) { Text(L("Đóng"), color = LeicaRed) }
            },
            dismissButton = { if (saved != null) TextButton(onClick = close) { Text(L("Đóng")) } },
        )
    }

    // ---- lời mời xem video (tự nguyện) sau mỗi 5 ảnh xuất ra
    if (Ads.showRewardPrompt) {
        AlertDialog(
            onDismissRequest = { Ads.showRewardPrompt = false },    // chưa xem thì vẫn bị khoá: bấm Lưu ảnh sẽ hiện lại lời mời
            title = { Text(L("Ủng hộ ứng dụng")) },
            text = { Text(Lp("Bạn đã xuất %lld ảnh. Hãy xem một video ngắn để tiếp tục xuất ảnh.", Ads.exportCount)) },
            confirmButton = { TextButton(onClick = { Ads.showRewardPrompt = false; (ctx as? Activity)?.let { Ads.presentRewarded(it) } }) { Text(L("Xem video"), color = LeicaRed) } },
            dismissButton = { TextButton(onClick = { Ads.showRewardPrompt = false }) { Text(L("Để sau")) } },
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

/** Thanh trên mỏng: logo nhỏ + tên tab + nút Cài đặt. */
@Composable
private fun TopBar(title: String, onSettings: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.background).statusBarsPadding().height(34.dp).padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Canvas(Modifier.size(18.dp)) {
            val r = size.minDimension / 2f
            val c = Offset(size.width / 2f, size.height / 2f)
            drawCircle(LeicaRed, r, c)
            val ring = Stroke(width = r * 0.096f)
            drawCircle(Color(0xFFF2F2F2), r * 0.654f, c, style = ring)
            drawCircle(Color(0xFFF2F2F2), r * 0.308f, c, style = ring)
        }
        Spacer(Modifier.size(6.dp))
        Text("hungdaica", color = Color(0xFFF2F2F2), fontWeight = FontWeight.ExtraBold, fontSize = 13.sp)
        Box(Modifier.weight(1f), contentAlignment = Alignment.Center) { Text(title, fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant) }
        Text("⚙", fontSize = 20.sp, color = Color(0xFFCCCCCC), modifier = Modifier.clickable(onClick = onSettings).padding(start = 8.dp))
    }
}
