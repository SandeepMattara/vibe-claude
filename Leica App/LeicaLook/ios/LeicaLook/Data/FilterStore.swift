import Foundation
import SwiftUI

struct StoreState {
    var user: [FilterItem] = []
    var favs: Set<String> = []
    var usage: [String: Int] = [:]
    var hidden: Set<String> = []
}

/// Toàn bộ dữ liệu nằm trong bộ nhớ riêng của app (Application Support). Không có mạng, không có telemetry.
@MainActor
final class FilterStore: ObservableObject {
    let builtin: [FilterItem]
    private let builtinIds: Set<String>
    private let order: [String: Int]
    private let fileURL: URL

    @Published private(set) var state = StoreState()

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("filters.json")
        builtin = FilterStore.loadBuiltin() + ExtraFilters.list
        builtinIds = Set(builtin.map { $0.id })
        order = Dictionary(uniqueKeysWithValues: builtin.enumerated().map { ($1.id, $0) })
        state = load()
    }

    private static func loadBuiltin() -> [FilterItem] {
        guard let url = Bundle.main.url(forResource: "builtin_vivo", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr.compactMap { o in
            guard let name = o["name"] as? String, let group = o["group"] as? String else { return nil }
            let id = "v:" + name.lowercased().replacingOccurrences(of: "[^a-z0-9]+", with: "_", options: .regularExpression)
            return FilterItem(id: id, name: name, group: group, params: FilterParams.fromVivoObject(o), builtin: true)
        }
    }

    // ---------------------------------------------------------------- truy vấn

    func find(_ id: String?) -> FilterItem? {
        guard let id = id else { return nil }
        return builtin.first { $0.id == id } ?? state.user.first { $0.id == id }
    }

    func visibleItems() -> [FilterItem] { builtin.filter { !state.hidden.contains($0.id) } + state.user }

    /// Filter dùng nhiều đứng trước; cùng số lần thì giữ thứ tự gốc.
    private func ranked(_ items: [FilterItem]) -> [FilterItem] {
        let userOrder = Dictionary(uniqueKeysWithValues: state.user.enumerated().map { ($1.id, 1000 + $0) })
        return items.sorted {
            let ua = state.usage[$0.id] ?? 0, ub = state.usage[$1.id] ?? 0
            if ua != ub { return ua > ub }
            return (order[$0.id] ?? userOrder[$0.id] ?? 0) < (order[$1.id] ?? userOrder[$1.id] ?? 0)
        }
    }

    func forGroup(_ group: String) -> [FilterItem] {
        if group == Groups.favorites { return ranked(visibleItems().filter { state.favs.contains($0.id) }) }
        return ranked(visibleItems().filter { $0.group == group })
    }

    /// Nhóm có sẵn + nhóm do người dùng tự đặt tên (tồn tại khi còn filter trong đó).
    func allGroups() -> [String] {
        var extra: [String] = []
        for f in state.user where !Groups.all.contains(f.group) && f.group != Groups.favorites && !extra.contains(f.group) { extra.append(f.group) }
        return Groups.all + extra
    }

    func groupsWithItems() -> [String] {
        let vis = visibleItems()
        return [Groups.favorites] + allGroups().filter { g in vis.contains { $0.group == g } }
    }

    func usage(_ id: String) -> Int { state.usage[id] ?? 0 }
    func isFav(_ id: String) -> Bool { state.favs.contains(id) }

    // ---------------------------------------------------------------- thay đổi

    @discardableResult
    func addUser(name: String, group: String, params: FilterParams) -> FilterItem {
        let item = FilterItem(id: "u:" + String(UUID().uuidString.prefix(12)), name: Sanitize.name(name) ?? "Filter", group: cleanGroup(group), params: params.sanitized(), builtin: false)
        update { $0.user.append(item) }
        return item
    }

    private func cleanGroup(_ raw: String?) -> String {
        let g = Sanitize.name(raw).map { String($0.prefix(24)).trimmingCharacters(in: .whitespaces) }
        guard let g = g, !g.isEmpty, g.caseInsensitiveCompare(Groups.favorites) != .orderedSame else { return Groups.mine }
        return Groups.all.first { $0.caseInsensitiveCompare(g) == .orderedSame } ?? g
    }

    func delete(_ id: String) {
        update {
            $0.user.removeAll { $0.id == id }
            $0.favs.remove(id)
            if builtinIds.contains(id) { $0.hidden.insert(id) }
        }
    }

    func restoreBuiltin() { update { $0.hidden = [] } }
    func toggleFav(_ id: String) { update { if $0.favs.contains(id) { $0.favs.remove(id) } else { $0.favs.insert(id) } } }
    func recordUse(_ id: String, weight: Int = 1) { update { $0.usage[id, default: 0] += weight } }

    private func update(_ f: (inout StoreState) -> Void) { var s = state; f(&s); state = s; save() }

    // ---------------------------------------------------------------- lưu/đọc

    private func toJSON(_ s: StoreState) -> [String: Any] {
        [
            "app": "LeicaLook", "version": 1,
            "user": s.user.map { ["id": $0.id, "name": $0.name, "group": $0.group, "p": $0.params.toArray()] as [String: Any] },
            "favs": Array(s.favs), "hidden": Array(s.hidden), "usage": s.usage,
        ]
    }

    private func fromJSON(_ data: Data, strict: Bool) -> StoreState? {
        if data.count > 20_000_000 { return nil }
        guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        if strict && (o["app"] as? String) != "LeicaLook" { return nil }
        var users: [FilterItem] = []
        var seen = Set<String>()
        let arr = (o["user"] as? [[String: Any]]) ?? []
        for f in arr.prefix(5000) {
            guard let pa = f["p"] as? [Any], pa.count >= FilterParams.basicSize, pa.count <= FilterParams.size else { continue }
            let nums = pa.map { ($0 as? NSNumber)?.intValue ?? 0 }
            guard let params = FilterParams.fromArray(nums) else { continue }
            var id = (f["id"] as? String) ?? ""
            let ok = id.range(of: "^u:[A-Za-z0-9-]{4,40}$", options: .regularExpression) != nil
            if !ok || seen.contains(id) { id = "u:" + String(UUID().uuidString.prefix(12)) }
            seen.insert(id)
            users.append(FilterItem(id: id, name: Sanitize.name(f["name"] as? String) ?? "Filter", group: cleanGroup(f["group"] as? String), params: params, builtin: false))
        }
        let known = builtinIds.union(users.map { $0.id })
        func strs(_ key: String) -> Set<String> { Set(((o[key] as? [Any]) ?? []).compactMap { $0 as? String }.filter { known.contains($0) }) }
        var usage: [String: Int] = [:]
        if let u = o["usage"] as? [String: Any] { for (k, v) in u where known.contains(k) { usage[k] = min(max((v as? NSNumber)?.intValue ?? 0, 0), 1_000_000) } }
        return StoreState(user: users, favs: strs("favs"), usage: usage, hidden: strs("hidden").filter { builtinIds.contains($0) })
    }

    private func load() -> StoreState {
        guard let data = try? Data(contentsOf: fileURL) else { return StoreState() }
        return fromJSON(data, strict: false) ?? StoreState()
    }

    private func save() {
        guard let data = try? JSONSerialization.data(withJSONObject: toJSON(state)) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    // ---------------------------------------------------------------- sao lưu / khôi phục

    func exportBackup() -> Data { (try? JSONSerialization.data(withJSONObject: toJSON(state), options: [.prettyPrinted])) ?? Data() }

    /// Gộp dữ liệu sao lưu vào máy hiện tại. Trả về số filter người dùng đã nhập, hoặc -1 nếu file không hợp lệ.
    func importBackup(_ data: Data) -> Int {
        guard let s = fromJSON(data, strict: true) else { return -1 }
        var idMap: [String: String] = [:]
        var added: [FilterItem] = []
        for f in s.user {
            if let ex = state.user.first(where: { $0.name == f.name && $0.params == f.params }) { idMap[f.id] = ex.id; continue }
            let nid = state.user.contains { $0.id == f.id } ? "u:" + String(UUID().uuidString.prefix(12)) : f.id
            idMap[f.id] = nid
            var g = f; g.id = nid
            added.append(g)
        }
        func m(_ id: String) -> String { idMap[id] ?? id }
        update {
            $0.user += added
            $0.favs.formUnion(s.favs.map(m))
            $0.hidden.formUnion(s.hidden)
            var u = $0.usage
            for (k, v) in s.usage { u[m(k)] = max(u[m(k)] ?? 0, v) }
            $0.usage = u
        }
        return added.count
    }
}
