package com.hung.vibefood.ui

import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.ui.draw.clip
import androidx.compose.ui.Alignment
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hung.vibefood.ai.GeminiBridge
import com.hung.vibefood.ai.GeminiFloat

/**
 * Popup hỏi Gemini, cách làm giống LeicaLook (Gemini tự lo mạng, trả lời ngay trên thanh nổi):
 * - Chưa chọn/nhập gì → mở Gemini nổi với micro bật sẵn, không dán gì, để tự nói.
 * - Đã chọn/nhập → chép câu hỏi (kèm vị trí + quán đã lưu) vào clipboard, mở Gemini nổi;
 *   dịch vụ Trợ năng (nếu bật) tự dán và bấm Gửi.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GeminiPopup(vm: MainViewModel, onDismiss: () -> Unit) {
    val ctx = LocalContext.current
    var query by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var askEnable by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { GeminiFloat.prewarm(ctx) }

    fun send(q: String) {
        if (q.isBlank()) {
            if (GeminiFloat.openSession(openMic = true)) onDismiss()
            else error = "Không bật được Gemini nổi (cần app Google/Gemini là trợ lý mặc định)."
            return
        }
        if (askGemini(ctx, vm, vm.geminiPrompt(q))) onDismiss()
        else error = "Không bật được Gemini nổi (cần app Google/Gemini là trợ lý mặc định). Câu hỏi đã được chép, có thể mở Gemini và dán."
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = C.Bg) {
        Column(
            Modifier.padding(horizontal = 20.dp).padding(bottom = 20.dp).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text("Hỏi Gemini", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = C.Text)
            Text("Chọn hoặc gõ câu hỏi: app tự điền kèm vị trí và các quán đã lưu quanh đây. Để trống: mở Gemini để bạn tự nói.", fontSize = 12.sp, color = C.Sub)
            OutlinedTextField(
                query, { query = it }, label = { Text("Bạn muốn ăn gì?") },
                placeholder = { Text("Để trống để nói trực tiếp với Gemini") }, modifier = Modifier.fillMaxWidth(),
            )
            androidx.compose.foundation.lazy.LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(listOf("Tìm quán ngon gần đây", "Ăn sáng gần đây", "Cafe yên tĩnh", "Quán nhậu ngon", "Món nước dưới 50k", "Ăn vặt buổi tối")) { s ->
                    Pill(s, selected = query == s) { query = if (query == s) "" else s }
                }
            }
            Button(
                onClick = { error = null; send(query) },
                modifier = Modifier.fillMaxWidth().height(52.dp), shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(containerColor = C.Accent),
            ) {
                Text(if (query.isBlank()) "✦  Hỏi Gemini (nói)" else "✦  Hỏi Gemini", color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.Bold)
            }
            GeminiBridge.status?.let { Text(it, fontSize = 12.sp, color = C.Sub) }
            error?.let { Text(it, fontSize = 13.sp, color = C.Accent) }
            AutoPasteRow(onNeedManual = { askEnable = true })
        }
    }

    if (askEnable) AutoPasteDialog { askEnable = false }
}


/**
 * Chép [prompt] vào clipboard, mở Gemini nổi; dịch vụ Trợ năng (nếu bật) tự dán và bấm Gửi.
 * Trả false nếu không mở được Gemini nổi (câu hỏi vẫn nằm trong clipboard).
 */
fun askGemini(ctx: android.content.Context, vm: MainViewModel, prompt: String): Boolean {
    GeminiFloat.prewarm(ctx)
    GeminiFloat.copyToClipboard(ctx, prompt)
    val auto = GeminiBridge.ensureEnabled(ctx)
    if (auto) GeminiBridge.arm()
    if (GeminiFloat.openSession()) {
        if (!auto) vm.toast("Đã chép câu hỏi — nhấn giữ ô chat của Gemini rồi Dán")
        return true
    }
    if (auto) GeminiBridge.cancel()
    return false
}

/** Dòng kiểm tra quyền tự dán + nút Bật (thử tự bật bằng quyền WRITE_SECURE_SETTINGS như LeicaLook). */
@Composable
fun AutoPasteRow(onNeedManual: () -> Unit) {
    val ctx = LocalContext.current
    var enabled by remember { mutableStateOf(GeminiBridge.isServiceEnabled(ctx)) }
    // Quay lại từ màn Cài đặt → kiểm tra lại
    androidx.lifecycle.compose.LifecycleResumeEffect(Unit) {
        enabled = GeminiBridge.isServiceEnabled(ctx)
        onPauseOrDispose { }
    }
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(if (enabled) C.NewBg else C.ManualBg)
            .padding(start = 12.dp, end = 4.dp, top = 4.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(if (enabled) "✓" else "!", color = if (enabled) C.NewFg else C.ManualFg, fontWeight = FontWeight.Bold)
        Column(Modifier.weight(1f).padding(start = 10.dp)) {
            Text("Tự dán & gửi vào Gemini", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = C.Text)
            Text(if (enabled) "Đang bật" else "Chưa bật — phải tự dán bằng tay", fontSize = 12.sp, color = C.Sub)
        }
        if (!enabled) TextButton(onClick = {
            enabled = GeminiBridge.ensureEnabled(ctx)
            if (!enabled) onNeedManual()
        }) { Text("Bật", color = C.Accent, fontWeight = FontWeight.Bold) }
    }
}

/** Hướng dẫn bật tay khi app chưa có quyền tự bật (kèm bước "cho phép cài đặt bị hạn chế" của Android 13+). */
@Composable
fun AutoPasteDialog(onDismiss: () -> Unit) {
    val ctx = LocalContext.current
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Bật tự dán và tự gửi?") },
        text = {
            Text(
                "Để Quán Ngon tự dán câu hỏi vào Gemini rồi bấm Gửi, bạn cần bật dịch vụ \"Quán Ngon – tự dán và gửi vào Gemini\" một lần:\n\n" +
                    "Cài đặt → Trợ năng → Ứng dụng đã cài đặt → Quán Ngon Quanh Đây → Bật.\n\n" +
                    "Nếu công tắc bị khóa (\"Cài đặt bị hạn chế\"): mở Thông tin ứng dụng → ⋮ → Cho phép cài đặt bị hạn chế, rồi bật lại.\n\n" +
                    "Dịch vụ chỉ hoạt động khoảng 40 giây sau khi bạn bấm Hỏi Gemini và chỉ với app Google; không lưu hay gửi đi nội dung màn hình. Bạn có thể tắt bất cứ lúc nào.",
            )
        },
        confirmButton = {
            TextButton(onClick = {
                onDismiss()
                runCatching { ctx.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
            }) { Text("Mở cài đặt Trợ năng", color = C.Accent) }
        },
        dismissButton = {
            TextButton(onClick = {
                onDismiss()
                runCatching {
                    ctx.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:${ctx.packageName}"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
            }) { Text("Thông tin ứng dụng") }
        },
    )
}
