package com.hung.notificationhub.summary

import android.util.Log
import java.io.IOException
import java.io.InterruptedIOException
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.delay
import kotlinx.coroutines.suspendCancellableCoroutine
import okhttp3.Call
import okhttp3.Callback
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONArray
import org.json.JSONObject
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Tóm tắt bằng Gemini API (cloud). Dữ liệu RỜI KHỎI MÁY: chỉ gọi khi người dùng bật
 * trong Cài đặt và bấm nút. Đầu vào đã qua [SummaryInputBuilder] (allowlist, cắt ngắn, che OTP).
 */
class GeminiCloudSummarizer(
    private val apiKey: String,
    private val model: String,
    /** Báo trạng thái cho UI (đang chờ, đang thử lại...). */
    private val onStatus: suspend (String) -> Unit = {},
) : Summarizer {

    override suspend fun summarize(batches: List<ConversationBatch>): Map<String, String> {
        // Dùng id ngắn c0, c1... trong prompt rồi map ngược về id thật
        val shortIds = batches.indices.associate { "c$it" to batches[it].id }
        val body = buildBody(batches).toString().toRequestBody(JSON)
        val request = Request.Builder()
            .url("https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent")
            .header("x-goog-api-key", apiKey)
            .post(body)
            .build()

        // Gói miễn phí hay trả 429 (quá lượt/phút) hoặc 5xx (quá tải): chờ rồi thử lại
        var attempt = 0
        while (true) {
            val started = System.currentTimeMillis()
            val (code, text) = try {
                execute(request)
            } catch (e: InterruptedIOException) {
                throw IOException("Gemini không trả kết quả sau ${CALL_TIMEOUT_S}s. Thử lại sau.")
            }
            Log.d(TAG, "HTTP $code in ${System.currentTimeMillis() - started}ms (attempt ${attempt + 1})")
            if (code in 200..299) return parse(text, shortIds)
            if ((code == 429 || code >= 500) && attempt < MAX_RETRIES) {
                attempt++
                val wait = RETRY_DELAY_MS * attempt
                onStatus(
                    (if (code == 429) "Gemini báo quá lượt" else "Gemini đang bận ($code)") +
                        ", thử lại lần $attempt sau ${wait / 1000}s…",
                )
                delay(wait)
                onStatus("Đang chờ Gemini trả lời…")
                continue
            }
            val message = runCatching { JSONObject(text).getJSONObject("error").getString("message") }
                .getOrDefault(text.take(200))
            throw IOException(
                when (code) {
                    429 -> "Gemini báo quá lượt gọi của gói miễn phí. Đợi khoảng 1 phút rồi bấm lại."
                    in 500..599 -> "Gemini đang quá tải ($code). Thử lại sau."
                    else -> "Gemini lỗi $code: $message"
                },
            )
        }
    }

    /** Gọi bất đồng bộ để huỷ được: rời màn hình / hết giờ thì request bị cắt ngay. */
    private suspend fun execute(request: Request): Pair<Int, String> =
        suspendCancellableCoroutine { cont ->
            val call = client.newCall(request)
            cont.invokeOnCancellation { call.cancel() }
            call.enqueue(object : Callback {
                override fun onFailure(call: Call, e: IOException) {
                    if (cont.isActive) cont.resumeWithException(e)
                }

                override fun onResponse(call: Call, response: Response) {
                    val result = runCatching { response.use { it.code to it.body!!.string() } }
                    result.onSuccess { if (cont.isActive) cont.resume(it) }
                        .onFailure { if (cont.isActive) cont.resumeWithException(it) }
                }
            })
        }

    private fun buildBody(batches: List<ConversationBatch>): JSONObject {
        val prompt = buildString {
            append(INSTRUCTIONS)
            batches.forEachIndexed { i, b ->
                append("\n\n### id=c$i\nApp: ${b.appLabel}\nNgười/cuộc chat: ${b.conversation}\nTin (cũ -> mới):\n")
                b.messages.forEach { append("- ").append(it).append('\n') }
            }
        }
        return JSONObject()
            .put("contents", JSONArray().put(JSONObject().put("parts", JSONArray().put(JSONObject().put("text", prompt)))))
            .put(
                "generationConfig",
                JSONObject()
                    .put("temperature", 0.3)
                    .put("responseMimeType", "application/json")
                    .put("responseSchema", RESPONSE_SCHEMA),
            )
    }

    private fun parse(raw: String, shortIds: Map<String, String>): Map<String, String> {
        // Ghép các phần text, bỏ phần "thought" nếu model trả về
        val parts = JSONObject(raw).getJSONArray("candidates").getJSONObject(0)
            .getJSONObject("content").getJSONArray("parts")
        val text = (0 until parts.length()).map { parts.getJSONObject(it) }
            .filter { !it.optBoolean("thought") }
            .joinToString("") { it.optString("text") }
        val items = JSONObject(text).getJSONArray("items")
        val out = HashMap<String, String>()
        for (i in 0 until items.length()) {
            val item = items.getJSONObject(i)
            val realId = shortIds[item.optString("id")] ?: continue
            out[realId] = item.optString("summary").trim()
        }
        return out
    }

    companion object {
        private const val TAG = "GeminiSummarizer"
        private const val CALL_TIMEOUT_S = 40L
        private const val MAX_RETRIES = 2
        private const val RETRY_DELAY_MS = 3_000L
        private val JSON = "application/json; charset=utf-8".toMediaType()

        /** callTimeout = giới hạn TỔNG thời gian một lần gọi, không chỉ thời gian chờ giữa các gói tin. */
        private val client = OkHttpClient.Builder()
            .connectTimeout(15, TimeUnit.SECONDS)
            .callTimeout(CALL_TIMEOUT_S, TimeUnit.SECONDS)
            .build()

        private const val INSTRUCTIONS =
            "Bạn giúp tôi đọc nhanh tin nhắn/email cá nhân. Với MỖI cuộc chat bên dưới, viết 1–3 câu " +
                "tiếng Việt tóm tắt chung người đó nói gì, muốn gì; nếu có việc tôi cần làm, câu hỏi cần trả lời " +
                "hoặc hẹn giờ thì nêu rõ. Không liệt kê từng tin, không bịa thêm. Trả về JSON đúng schema, " +
                "mỗi cuộc chat một phần tử với đúng id đã cho."

        private val RESPONSE_SCHEMA = JSONObject("""
            {"type":"OBJECT","properties":{"items":{"type":"ARRAY","items":{"type":"OBJECT",
            "properties":{"id":{"type":"STRING"},"summary":{"type":"STRING"}},"required":["id","summary"]}}},
            "required":["items"]}
        """.trimIndent())
    }
}
