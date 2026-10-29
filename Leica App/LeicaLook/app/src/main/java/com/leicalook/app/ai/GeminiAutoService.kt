package com.leicalook.app.ai

import android.accessibilityservice.AccessibilityService
import android.graphics.Rect
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Tự dán ảnh + mô tả vào thanh Gemini nổi rồi bấm Gửi. Chỉ hành động trong [GeminiBridge.WINDOW_MS] sau khi
 * người dùng bấm "Gemini nổi" và chỉ với cửa sổ của app Google; không lưu hay gửi đi bất cứ nội dung màn hình nào.
 */
class GeminiAutoService : AccessibilityService() {
    private val google = "com.google.android.googlequicksearchbox"
    private val sendRe = Regex("(?i)^(send|submit|gửi|send message|submit prompt|gửi tin nhắn|gửi lời nhắc|gửi câu lệnh)\\b.*")
    private var lastRun = 0L
    private var lastDump = 0L
    private var pasteTries = 0
    private val debugLog = false  // bật khi cần hiệu chỉnh bộ dò nút (ghi cấu trúc cửa sổ Gemini vào logcat)

    override fun onInterrupt() {}

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        if (!GeminiBridge.active) { if (GeminiBridge.stage != GeminiBridge.STAGE_IDLE) GeminiBridge.finish("Hết thời gian chờ Gemini."); return }
        val now = System.currentTimeMillis()
        if (now - lastRun < 300) return
        lastRun = now
        val root = rootInActiveWindow ?: windows.mapNotNull { it.root }.firstOrNull { it.packageName?.toString() == google } ?: return
        try {
            if (root.packageName?.toString() != google) return
            val nodes = flatten(root)
            if (debugLog) dump(nodes)
            when (GeminiBridge.stage) {
                GeminiBridge.STAGE_PASTE -> stepPaste(nodes)
                GeminiBridge.STAGE_SEND -> stepSend(nodes)
            }
        } finally { root.recycle() }
    }

    private fun inputBox(nodes: List<AccessibilityNodeInfo>) = nodes.firstOrNull { it.isEditable && it.isVisibleToUser }

    private fun stepPaste(nodes: List<AccessibilityNodeInfo>) {
        val edit = inputBox(nodes)
        if (edit == null) { GeminiBridge.status = "Đang chờ ô Hỏi Gemini…"; return }
        if (System.currentTimeMillis() - GeminiBridge.stageAt < 700) return        // cho thanh nổi dựng xong
        edit.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
        edit.performAction(AccessibilityNodeInfo.ACTION_CLICK)
        val ok = edit.performAction(AccessibilityNodeInfo.ACTION_PASTE)
        pasteTries++
        if (debugLog) android.util.Log.d("GeminiAuto", "paste ok=$ok try=$pasteTries")
        GeminiBridge.toStage(GeminiBridge.STAGE_SEND, "Đã dán. Đang chờ nút Gửi…")
    }

    private fun stepSend(nodes: List<AccessibilityNodeInfo>) {
        val edit = inputBox(nodes)
        val empty = edit == null || edit.isShowingHintText || edit.text.isNullOrEmpty()
        if (empty) {                                                                  // dán chưa vào: thử lại vài lần
            if (System.currentTimeMillis() - GeminiBridge.stageAt > 1500 && pasteTries < 4) { GeminiBridge.toStage(GeminiBridge.STAGE_PASTE, "Dán lại…") }
            return
        }
        val send = findSend(nodes, edit)
        if (send == null) { GeminiBridge.status = "Đang chờ nút Gửi…"; return }
        if (!send.isEnabled) { GeminiBridge.status = "Đang chờ ảnh đính kèm tải lên…"; return }
        if (send.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
            pasteTries = 0
            GeminiBridge.finish("Đã gửi. Chờ Gemini tạo ảnh xong rồi bấm Chia sẻ → Leica Look.")
        }
    }

    /** Nút Gửi: ưu tiên nút có nhãn "Gửi/Send"; nếu không có nhãn thì lấy nút bấm được nằm bên phải, thấp nhất trong khung nhập. */
    private fun findSend(nodes: List<AccessibilityNodeInfo>, edit: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        nodes.firstOrNull { it.isClickable && it.isVisibleToUser && label(it).let { l -> l.isNotEmpty() && sendRe.matches(l) } }?.let { return it }
        val eb = Rect().also { edit?.getBoundsInScreen(it) }
        return nodes.filter { it.isClickable && it.isVisibleToUser && it !== edit }
            .filter { n -> val r = Rect().also { n.getBoundsInScreen(it) }; r.centerY() >= eb.centerY() && r.width() < 400 }
            .maxWithOrNull(compareBy<AccessibilityNodeInfo> { n -> Rect().also { n.getBoundsInScreen(it) }.centerX() }.thenBy { n -> Rect().also { n.getBoundsInScreen(it) }.centerY() })
    }

    private fun label(n: AccessibilityNodeInfo): String = (n.contentDescription?.toString() ?: n.text?.toString() ?: "").trim()

    private fun flatten(root: AccessibilityNodeInfo): List<AccessibilityNodeInfo> {
        val out = ArrayList<AccessibilityNodeInfo>()
        fun walk(n: AccessibilityNodeInfo?, depth: Int) {
            if (n == null || depth > 40 || out.size > 800) return
            out.add(n)
            for (i in 0 until n.childCount) walk(n.getChild(i), depth + 1)
        }
        walk(root, 0)
        return out
    }

    private fun dump(nodes: List<AccessibilityNodeInfo>) {
        val now = System.currentTimeMillis()
        if (now - lastDump < 2500) return
        lastDump = now
        val sb = StringBuilder("stage=${GeminiBridge.stage}\n")
        for (n in nodes) {
            val t = n.text?.toString()?.take(30).orEmpty(); val d = n.contentDescription?.toString()?.take(50).orEmpty()
            if (t.isEmpty() && d.isEmpty() && !n.isClickable && !n.isEditable) continue
            val r = Rect().also { n.getBoundsInScreen(it) }
            sb.append("  ${n.className?.toString()?.substringAfterLast('.')} t='$t' d='$d' clk=${n.isClickable} en=${n.isEnabled} edit=${n.isEditable} hint=${n.isShowingHintText} ${r.left},${r.top},${r.right},${r.bottom}\n")
        }
        android.util.Log.d("GeminiAuto", sb.toString())
    }
}
