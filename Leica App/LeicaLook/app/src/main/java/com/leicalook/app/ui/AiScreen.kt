package com.leicalook.app.ui

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.leicalook.app.ai.GeminiBridge
import com.leicalook.app.ai.QuickPrompts
import com.leicalook.app.ai.GeminiFloat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Tạo / sửa ảnh bằng Gemini nổi (tài khoản Google trên máy, Leica Look không dùng mạng):
 * ảnh đang mở + mô tả được chép vào clipboard rồi bật thanh Gemini nổi; một lần Dán đưa cả hai vào ô "Hỏi Gemini".
 */
@Composable
fun AiScreen(vm: AppViewModel) {
    BackHandler { vm.closeAi() }
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    var prompt by remember { mutableStateOf("") }
    var askEnable by remember { mutableStateOf(false) }
    androidx.compose.runtime.LaunchedEffect(Unit) { GeminiFloat.prewarm(ctx) }

    /** Chép ảnh + mô tả vào CÙNG MỘT mục clipboard rồi bật Gemini nổi. */
    fun sendFloat() {
        if (prompt.isBlank()) { vm.aiError = "Hãy nhập hoặc đọc mô tả ảnh."; return }
        vm.aiError = null
        scope.launch {
            val shareUri: Uri? = withContext(Dispatchers.IO) { runCatching { vm.aiShareUri() }.getOrNull() }
            if (shareUri == null) { vm.aiError = "Không đọc được ảnh đang mở."; return@launch }
            withContext(Dispatchers.IO) { GeminiFloat.copyToClipboard(ctx, prompt.trim(), shareUri) }
            val auto = GeminiBridge.ensureEnabled(ctx)
            if (auto) GeminiBridge.arm()                       // dịch vụ tự dán + bấm Gửi
            if (GeminiFloat.openSession()) {
                if (!auto) Toast.makeText(ctx, "Bấm giữ ô \"Hỏi Gemini\" → Dán (ảnh + mô tả).", Toast.LENGTH_LONG).show()
            } else { if (auto) GeminiBridge.cancel(); vm.aiError = "Không bật được Gemini nổi trên máy này (cần app Google/Gemini là trợ lý mặc định)." }
        }
    }

    if (askEnable) AlertDialog(
        onDismissRequest = { askEnable = false },
        title = { Text("Bật tự dán và tự gửi?") },
        text = {
            Text(
                "Để Leica Look tự dán ảnh + mô tả vào Gemini rồi bấm Gửi, bạn cần bật dịch vụ \"Leica Look – tự dán và gửi vào Gemini\" một lần:\n\n" +
                    "Cài đặt → Trợ năng → Ứng dụng đã cài đặt → Leica Look → Bật.\n\n" +
                    "Dịch vụ chỉ hoạt động khoảng 40 giây sau khi bạn bấm Gemini nổi và chỉ với app Google; không lưu hay gửi đi nội dung màn hình. Bạn có thể tắt bất cứ lúc nào. Không bật thì bạn tự dán và tự gửi bằng tay.",
            )
        },
        confirmButton = { TextButton(onClick = { askEnable = false; runCatching { ctx.startActivity(Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } }) { Text("Mở cài đặt Trợ năng", color = LeicaRed) } },
        dismissButton = { TextButton(onClick = { askEnable = false }) { Text("Để sau") } },
    )

    Surface(Modifier.fillMaxSize(), color = Color(0xFF0B0B0B), contentColor = Color.White) {
        Column(Modifier.fillMaxSize().statusBarsPadding().imePadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = { vm.closeAi() }) { Text("✕ Đóng", color = Color.White) }
                Text("Tạo ảnh AI (Gemini)", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
            }

            Box(Modifier.weight(1f).fillMaxWidth().background(Color.Black), contentAlignment = Alignment.Center) {
                Column(Modifier.padding(24.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Cách dùng", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
                    Text(
                        "1. Chọn nhanh một phong cách (Sống động, Anime, Cartoon…) hoặc tự gõ mô tả. Ví dụ: “đổi nền thành bãi biển hoàng hôn, giữ nguyên khuôn mặt”.\n" +
                            "2. Bấm “Gemini nổi”: ảnh đang mở + mô tả được chép vào clipboard và thanh Gemini bật lên ngay trên app (chỉ bấm một lần, bấm lại sẽ tắt).\n" +
                            "3. Nếu đã bật “tự dán và tự gửi”: chỉ cần chờ, Leica Look tự dán và bấm Gửi. Nếu chưa: bấm giữ ô “Hỏi Gemini” → Dán rồi bấm Gửi.\n" +
                            "4. Tạo xong, bấm Chia sẻ → Leica Look để đưa ảnh về chỉnh tiếp.",
                        color = Color(0xFFAAAAAA), fontSize = 13.sp,
                    )
                }
            }

            Column(
                Modifier.fillMaxWidth().heightIn(max = 460.dp).background(MaterialTheme.colorScheme.surface).navigationBarsPadding()
                    .verticalScroll(rememberScrollState()).padding(horizontal = 14.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                vm.aiError?.let { Text(it, color = Color(0xFFFF8A80), fontSize = 13.sp) }

                OutlinedTextField(prompt, { prompt = it }, modifier = Modifier.fillMaxWidth(), minLines = 2, maxLines = 3, placeholder = { Text("Mô tả ảnh hoặc chọn nhanh bên dưới…") })
                Button(onClick = { sendFloat() }, modifier = Modifier.fillMaxWidth()) { Text("✨ Gemini nổi (không rời app)", fontWeight = FontWeight.Bold) }
                Text("Chọn nhanh", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                @OptIn(ExperimentalLayoutApi::class)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    QuickPrompts.all.forEach { (name, full) ->
                        FilterChip(prompt.trim() == full, {
                            // ô trống hoặc đang là một prompt mẫu khác -> thay; đã có chữ riêng -> nối thêm bên dưới
                            prompt = if (prompt.isBlank() || QuickPrompts.all.containsValue(prompt.trim())) full else prompt.trim() + "\n" + full
                            vm.aiError = null
                        }, label = { Text(name) })
                    }
                }
                GeminiBridge.status?.let { st ->
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(st, fontSize = 13.sp, color = Color(0xFFFFD27A), modifier = Modifier.weight(1f))
                        if (GeminiBridge.stage != GeminiBridge.STAGE_IDLE) TextButton(onClick = { GeminiBridge.cancel() }) { Text("Dừng") }
                    }
                }
                if (!GeminiBridge.isServiceEnabled(ctx)) TextButton(onClick = { askEnable = true }, contentPadding = PaddingValues(0.dp)) { Text("Bật tự dán và tự gửi (tuỳ chọn)", color = Color(0xFFBBBBBB), fontSize = 12.sp) }
                Text(
                    "Dùng tài khoản Google đang đăng nhập trong app Gemini; Gemini tự chọn model theo gói của bạn. Leica Look không gửi gì qua mạng.",
                    fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}
