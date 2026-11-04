package com.hdc.leicalook.data

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.hdc.leicalook.codec.Sanitize
import com.hdc.leicalook.model.FilterItem
import com.hdc.leicalook.model.FilterParams
import com.hdc.leicalook.model.Groups
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

data class StoreState(
    val user: List<FilterItem> = emptyList(),
    val favs: Set<String> = emptySet(),
    val usage: Map<String, Int> = emptyMap(),
    val hidden: Set<String> = emptySet(),
)

/** Toàn bộ dữ liệu nằm trong bộ nhớ riêng của app (filesDir). Không có mạng, không có telemetry. */
class FilterStore(private val ctx: Context) {
    private val file = File(ctx.filesDir, "filters.json")
    val builtin: List<FilterItem> = loadBuiltin() + ExtraFilters.list
    private val builtinIds = builtin.map { it.id }.toSet()
    private val order = builtin.mapIndexed { i, f -> f.id to i }.toMap()

    var state by mutableStateOf(load())
        private set

    private fun loadBuiltin(): List<FilterItem> {
        val arr = JSONArray(ctx.assets.open("builtin_vivo.json").bufferedReader().use { it.readText() })
        return List(arr.length()) { i ->
            val o = arr.getJSONObject(i)
            val name = o.getString("name")
            FilterItem("v:" + name.lowercase().replace(Regex("[^a-z0-9]+"), "_"), name, o.getString("group"), FilterParams.fromVivoObject(o), true)
        }
    }

    // ---------------------------------------------------------------- truy vấn

    fun find(id: String?): FilterItem? = id?.let { i -> builtin.firstOrNull { it.id == i } ?: state.user.firstOrNull { it.id == i } }

    fun visibleItems(): List<FilterItem> = visible()

    private fun visible(): List<FilterItem> = (builtin.filter { it.id !in state.hidden } + state.user)

    /** Filter dùng nhiều đứng trước; cùng số lần thì giữ thứ tự gốc. */
    private fun ranked(items: List<FilterItem>): List<FilterItem> {
        val userOrder = state.user.mapIndexed { i, f -> f.id to (1000 + i) }.toMap()
        return items.sortedWith(
            compareByDescending<FilterItem> { state.usage[it.id] ?: 0 }
                .thenBy { order[it.id] ?: userOrder[it.id] ?: 0 }
        )
    }

    fun forGroup(group: String): List<FilterItem> =
        if (group == Groups.FAVORITES) ranked(visible().filter { it.id in state.favs })
        else ranked(visible().filter { it.group == group })

    /** Nhóm có sẵn + nhóm do người dùng tự đặt tên (tồn tại khi còn filter trong đó). */
    fun allGroups(): List<String> = Groups.all + state.user.map { it.group }.filter { it !in Groups.all && it != Groups.FAVORITES }.distinct()

    fun groupsWithItems(): List<String> =
        listOf(Groups.FAVORITES) + allGroups().filter { g -> visible().any { it.group == g } }

    fun usage(id: String) = state.usage[id] ?: 0
    fun isFav(id: String) = id in state.favs

    // ---------------------------------------------------------------- thay đổi

    fun addUser(name: String, group: String, params: FilterParams): FilterItem {
        val item = FilterItem("u:" + UUID.randomUUID().toString().take(12), Sanitize.name(name) ?: "Filter", cleanGroup(group), params.sanitized(), false)
        update { it.copy(user = it.user + item) }
        return item
    }

    private fun cleanGroup(raw: String?): String {
        val g = Sanitize.name(raw)?.take(24)?.trim()
        return if (g.isNullOrEmpty() || g.equals(Groups.FAVORITES, true)) Groups.MINE else (Groups.all.firstOrNull { it.equals(g, true) } ?: g)
    }

    fun delete(id: String) = update {
        it.copy(
            user = it.user.filterNot { f -> f.id == id },
            favs = it.favs - id,
            hidden = if (id in builtinIds) it.hidden + id else it.hidden,
        )
    }

    fun restoreBuiltin() = update { it.copy(hidden = emptySet()) }

    fun toggleFav(id: String) = update { it.copy(favs = if (id in it.favs) it.favs - id else it.favs + id) }

    fun recordUse(id: String, weight: Int = 1) = update { it.copy(usage = it.usage + (id to ((it.usage[id] ?: 0) + weight))) }

    private fun update(f: (StoreState) -> StoreState) { state = f(state); save() }

    // ---------------------------------------------------------------- lưu/đọc

    private fun toJson(s: StoreState) = JSONObject().apply {
        put("app", "LeicaLook"); put("version", 1)
        put("user", JSONArray().also { a ->
            s.user.forEach { f -> a.put(JSONObject().put("id", f.id).put("name", f.name).put("group", f.group).put("p", JSONArray(f.params.toArray().toList()))) }
        })
        put("favs", JSONArray(s.favs.toList()))
        put("hidden", JSONArray(s.hidden.toList()))
        put("usage", JSONObject().also { o -> s.usage.forEach { (k, v) -> o.put(k, v) } })
    }

    private fun fromJson(text: String, strict: Boolean): StoreState? = runCatching {
        if (text.length > 20_000_000) return null
        val o = JSONObject(text)
        if (strict && o.optString("app") != "LeicaLook") return null
        val users = ArrayList<FilterItem>()
        val arr = o.optJSONArray("user") ?: JSONArray()
        val seen = HashSet<String>()
        for (i in 0 until minOf(arr.length(), 5000)) {
            val f = arr.optJSONObject(i) ?: continue
            val params = FilterParams.fromJson(f) ?: continue
            var id = f.optString("id")
            if (!Regex("^u:[A-Za-z0-9-]{4,40}$").matches(id) || !seen.add(id)) id = "u:" + UUID.randomUUID().toString().take(12).also { seen.add(it) }
            val g = cleanGroup(f.optString("group"))
            users.add(FilterItem(id, Sanitize.name(f.optString("name")) ?: "Filter", g, params, false))
        }
        val known = builtinIds + users.map { it.id }
        fun strs(key: String) = o.optJSONArray(key)?.let { a -> (0 until a.length()).mapNotNull { a.optString(it) }.filter { it in known }.toSet() } ?: emptySet()
        val usage = HashMap<String, Int>()
        o.optJSONObject("usage")?.let { u -> u.keys().forEach { k -> if (k in known) usage[k] = u.optInt(k).coerceIn(0, 1_000_000) } }
        StoreState(users, strs("favs"), usage, strs("hidden").filter { it in builtinIds }.toSet())
    }.getOrNull()

    private fun load(): StoreState =
        if (file.exists()) runCatching { fromJson(file.readText(), strict = false) }.getOrNull() ?: StoreState() else StoreState()

    private fun save() {
        val tmp = File(file.path + ".tmp")
        tmp.writeText(toJson(state).toString())
        tmp.renameTo(file)
    }

    // ---------------------------------------------------------------- sao lưu / khôi phục

    fun exportBackup(): String = toJson(state).toString(1)

    /** Gộp dữ liệu sao lưu vào máy hiện tại. Trả về số filter người dùng đã nhập, hoặc -1 nếu file không hợp lệ. */
    fun importBackup(text: String): Int {
        val s = fromJson(text, strict = true) ?: return -1
        val existing = state.user.map { it.name to it.params }.toSet()
        val idMap = HashMap<String, String>()
        val added = ArrayList<FilterItem>()
        for (f in s.user) {
            if ((f.name to f.params) in existing) { state.user.firstOrNull { it.name == f.name && it.params == f.params }?.let { idMap[f.id] = it.id }; continue }
            val nid = if (state.user.any { it.id == f.id }) "u:" + UUID.randomUUID().toString().take(12) else f.id
            idMap[f.id] = nid
            added.add(f.copy(id = nid))
        }
        fun m(id: String) = idMap[id] ?: id
        update {
            it.copy(
                user = it.user + added,
                favs = it.favs + s.favs.map(::m),
                hidden = it.hidden + s.hidden,
                usage = (it.usage.keys + s.usage.keys.map(::m)).associateWith { k ->
                    maxOf(it.usage[k] ?: 0, s.usage.entries.firstOrNull { e -> m(e.key) == k }?.value ?: 0)
                },
            )
        }
        return added.size
    }
}
