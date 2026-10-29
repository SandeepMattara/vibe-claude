package com.leicalook.app.obj

import android.content.Context
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.io.File

/** Các model nằm trong assets (cài sẵn trong APK, không cần mạng). Lần đầu mở công cụ sẽ chép ra bộ nhớ riêng của app. */
object ModelStore {
    private const val VERSION = 4
    private fun dir(ctx: Context) = File(ctx.filesDir, "models")
    private fun marker(ctx: Context) = File(dir(ctx), ".installed_v$VERSION")

    fun file(ctx: Context, rel: String) = File(dir(ctx), rel)
    fun isReady(ctx: Context) = marker(ctx).exists()

    /** Chép toàn bộ model từ assets ra filesDir (ONNX cần đường dẫn file vì có dữ liệu ngoài .data). */
    fun install(ctx: Context, onProgress: (Float) -> Unit = {}) {
        if (isReady(ctx)) return
        File(dir(ctx), "lama.tflite").delete()             // model xoá vật thể không còn dùng
        val files = ArrayList<String>()
        fun walk(path: String) {
            val list = ctx.assets.list(path) ?: return
            if (list.isEmpty()) files.add(path) else list.forEach { walk("$path/$it") }
        }
        walk("models")
        val total = files.sumOf { ctx.assets.openFd(it).use { fd -> fd.length } }.coerceAtLeast(1L)
        var done = 0L
        val buf = ByteArray(1 shl 20)
        for (f in files) {
            val out = File(dir(ctx), f.removePrefix("models/"))
            out.parentFile?.mkdirs()
            val size = ctx.assets.openFd(f).use { it.length }
            if (out.exists() && out.length() == size) { done += size; onProgress(done.toFloat() / total); continue }   // đã có sẵn, không chép lại
            val tmp = File(out.path + ".tmp")
            ctx.assets.open(f).use { ins -> tmp.outputStream().use { os ->
                while (true) { val n = ins.read(buf); if (n <= 0) break; os.write(buf, 0, n); done += n; onProgress(done.toFloat() / total) }
            } }
            tmp.renameTo(out)
        }
        marker(ctx).writeText("ok")
    }
}

object Ort {
    val env: OrtEnvironment by lazy { OrtEnvironment.getEnvironment() }
    fun session(f: File, threads: Int = 4): OrtSession {
        val o = OrtSession.SessionOptions()
        o.setIntraOpNumThreads(threads)
        o.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
        return env.createSession(f.absolutePath, o)
    }
}
