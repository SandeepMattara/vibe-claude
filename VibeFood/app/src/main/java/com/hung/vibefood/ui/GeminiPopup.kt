package com.hung.vibefood.ui

import android.app.Activity
import android.content.Intent
import android.provider.Settings
import android.speech.RecognizerIntent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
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
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hung.vibefood.ai.GeminiBridge
import com.hung.vibefood.ai.GeminiFloat

const val DEFAULT_GEMINI_QUERY = "Tìm quán ngon gần đây"

/**
 * Popup hỏi Gemini: gõ hoặc nói câu hỏi → chép câu hỏi (kèm vị trí + quán đã lưu) vào clipboard
 * → bật thanh Gemini nổi của hệ thống; dịch vụ Trợ năng (nếu bật) tự dán và bấm Gửi.
 * Cách làm giống LeicaLook: Gemini tự lo mạng và trả lời ngay trên thanh nổi.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GeminiPopup(vm: MainViewModel, onDismiss: () -> Unit) {
    val ctx = LocalContext.current
    var query by remember { mutableStateOf(DEFAULT_GEMINI_QUERY) }
    var error by remember { mutableStateOf<String?>(null) }
    var askEnable by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { GeminiFloat.prewarm(ctx) }

    fun send(q: String) {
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

    val voice = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { res ->
        if (res.resultCode == Activity.RESULT_OK) {
            res.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()?.let { spoken ->
                query = spoken
                send(spoken) // nói xong là hỏi luôn
            }
        }
    }

    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = C.Bg) {
        Column(
            Modifier.padding(horizontal = 20.dp).padding(bottom = 20.dp).navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text("Hỏi Gemini", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = C.Text)
            Text("Gemini nhận kèm vị trí và các quán đã lưu quanh đây, trả lời ngay trên thanh nổi.", fontSize = 12.sp, color = C.Sub)
            OutlinedTextField(query, { query = it }, label = { Text("Bạn muốn ăn gì?") }, modifier = Modifier.fillMaxWidth())
            androidx.compose.foundation.lazy.LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(listOf("Ăn sáng gần đây", "Cafe yên tĩnh", "Quán nhậu ngon", "Món nước dưới 50k", "Ăn vặt buổi tối")) { s ->
                    Pill(s, selected = query == s) { query = s }
                }
            }
            Row {
                OutlinedButton(
                    onClick = {
                        error = null
                        runCatching {
                            voice.launch(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "vi-VN")
                                .putExtra(RecognizerIntent.EXTRA_PROMPT, "Bạn muốn ăn gì?"))
                        }.onFailure { error = "Máy không có dịch vụ nhận giọng nói" }
                    },
                    modifier = Modifier.weight(1f).height(52.dp), shape = RoundedCornerShape(14.dp),
                ) { Text("🎤  Nói", color = C.Text, fontSize = 16.sp) }
                Spacer(Modifier.width(10.dp))
                Button(
                    onClick = { error = null; send(query) },
                    modifier = Modifier.weight(2f).height(52.dp), shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = C.Accent),
                ) { Text("✦  Hỏi Gemini", color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.Bold) }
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
        title = { Text("Tự dán & gửi vào Gemini") },
        text = { Text("Vào Cài đặt → Trợ năng → \"Quán Ngon – tự dán và gửi vào Gemini\" và bật lên. Dịch vụ chỉ hoạt động 40 giây sau khi bấm Hỏi Gemini, chỉ với app Google.") },
        confirmButton = {
            TextButton(onClick = {
                askEnable = false
                runCatching { ctx.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
            }) { Text("Mở Cài đặt") }
        },
        dismissButton = { TextButton(onClick = { askEnable = false }) { Text("Để sau") } },
    )
}

