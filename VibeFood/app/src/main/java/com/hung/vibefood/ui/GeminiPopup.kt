package com.hung.vibefood.ui

import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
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
        GeminiFloat.copyToClipboard(ctx, vm.geminiPrompt(q))
        val auto = GeminiBridge.ensureEnabled(ctx)
        if (auto) GeminiBridge.arm()
        if (GeminiFloat.openSession()) {
            if (!auto) vm.toast("Đã chép câu hỏi — nhấn giữ ô chat của Gemini rồi Dán")
            onDismiss()
        } else {
            if (auto) GeminiBridge.cancel()
            error = "Không bật được Gemini nổi (cần app Google/Gemini là trợ lý mặc định). Câu hỏi đã được chép, có thể mở Gemini và dán."
        }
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
            if (!GeminiBridge.isServiceEnabled(ctx)) TextButton(onClick = { askEnable = true }, contentPadding = PaddingValues(0.dp)) {
                Text("Bật tự dán và tự gửi (tuỳ chọn)", fontSize = 12.sp, color = C.Sub)
            }
        }
    }

    if (askEnable) AlertDialog(
        onDismissRequest = { askEnable = false },
        title = { Text("Bật tự dán và tự gửi?") },
        text = {
            Text(
                "Để Quán Ngon tự dán câu hỏi vào Gemini rồi bấm Gửi, bạn cần bật dịch vụ \"Quán Ngon – tự dán và gửi vào Gemini\" một lần:\n\n" +
                    "Cài đặt → Trợ năng → Ứng dụng đã cài đặt → Quán Ngon Quanh Đây → Bật.\n\n" +
                    "Dịch vụ chỉ hoạt động khoảng 40 giây sau khi bạn bấm Hỏi Gemini và chỉ với app Google; không lưu hay gửi đi nội dung màn hình. Bạn có thể tắt bất cứ lúc nào. Không bật thì bạn tự dán và tự gửi bằng tay.",
            )
        },
        confirmButton = {
            TextButton(onClick = {
                askEnable = false
                runCatching { ctx.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
            }) { Text("Mở cài đặt Trợ năng", color = C.Accent) }
        },
        dismissButton = { TextButton(onClick = { askEnable = false }) { Text("Để sau") } },
    )
}

