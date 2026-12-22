import SwiftUI

// Giao diện fetch/pull toàn bộ git repo trong ~/Desktop/Terralogic.
// Pull chỉ fast-forward; repo có thay đổi chưa commit thì bỏ qua.

let root = NSHomeDirectory() + "/Desktop/Terralogic"
let excluded: Set<String> = []
// Nút 1:1: repo nhóm mobile và các nhánh chính được giữ lại.
let mobilePrefix = "blazeup-mobile-"
let mainBranches = ["dev", "dev_new", "production"]

@discardableResult
func git(_ dir: String, _ args: [String]) -> (Int32, String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    p.arguments = ["-C", dir] + args
    var env = ProcessInfo.processInfo.environment
    env["GIT_TERMINAL_PROMPT"] = "0"
    p.environment = env
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return (-1, "\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus,
            String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
}

enum RepoState: Equatable {
    case idle, working, upToDate, behind(Int), pulled(Int), dirty(Int), noUpstream, error(String)
    case synced(String), warn(String)

    var label: String {
        switch self {
        case .idle: return "—"
        case .working: return "Đang chạy…"
        case .upToDate: return "Mới nhất"
        case .behind(let n): return "Chờ pull \(n)"
        case .pulled(let n): return "Đã pull \(n)"
        case .dirty(let n): return "Có thay đổi local (chờ \(n))"
        case .noUpstream: return "Không có upstream"
        case .error(let m), .synced(let m), .warn(let m): return m
        }
    }
    var icon: String {
        switch self {
        case .upToDate, .pulled, .synced: return "checkmark.circle.fill"
        case .behind: return "arrow.down.circle.fill"
        case .dirty, .noUpstream, .warn: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        default: return "circle"
        }
    }
    var color: Color {
        switch self {
        case .upToDate, .pulled, .synced: return .green
        case .behind: return .blue
        case .dirty, .noUpstream, .warn: return .orange
        case .error: return .red
        default: return .secondary
        }
    }
}

struct Repo: Identifiable {
    let id: String
    var name: String { (id as NSString).lastPathComponent }
    var branch = ""
    var state: RepoState = .idle
}

@MainActor
final class Model: ObservableObject {
    @Published var repos: [Repo] = []
    @Published var busy = false

    init() { scan() }

    func scan() {
        // Dùng find để tìm tất cả .git directory đến depth 3, nhanh hơn FileManager
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/find")
        p.arguments = [root, "-maxdepth", "3", "-name", ".git", "-type", "d"]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { repos = []; return }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let lines = String(decoding: data, as: UTF8.self)
            .split(separator: "\n").map { String($0.dropLast(5)) } // bỏ "/.git"
            .filter { $0 != root } // bỏ root repo
            .sorted()

        var seenRemotes: Set<String> = []
        repos = lines.filter { path in
            let name = (path as NSString).lastPathComponent
            if excluded.contains(name) { return false }
            let remote = git(path, ["remote", "get-url", "origin"]).1
                .replacingOccurrences(of: ".git", with: "")
            if remote.isEmpty { return true }
            return seenRemotes.insert(remote).inserted
        }
        .map { Repo(id: $0, branch: git($0, ["branch", "--show-current"]).1) }
        .sorted { Model.sortKey($0.id) < Model.sortKey($1.id) }
    }

    // Đơn lẻ (0) → cặp BE/FE (1) → mobile (2), trong mỗi nhóm sort theo cặp liên quan
    nonisolated static func sortKey(_ path: String) -> String {
        let name = (path as NSString).lastPathComponent
        let rel = String(path.dropFirst(root.count + 1))

        // Mobile repos → nhóm 2, sort theo cặp liên quan
        if name.hasPrefix("blazeup-mobile-") {
            let base = name.replacingOccurrences(of: "blazeup-mobile-", with: "")
            // app luôn đầu tiên
            if base == "app" { return "2-00-app" }
            if base == "blazey-lib" { return "2-01-blazey-lib" }
            if base == "common-widgets" { return "2-02-common-widgets" }
            // Các cặp module-lib: expense, messaging, support, clockin, vms
            let pairs: [(String, String)] = [
                ("expense", "2-03"), ("messaging", "2-04"), ("support", "2-05"),
                ("clockin-clockout-lib", "2-06"), ("vms-attendance-lib", "2-07")
            ]
            for (key, order) in pairs {
                if base.hasPrefix(key) {
                    let suffix = base.hasSuffix("-lib") ? "b" : "a"
                    return "\(order)\(suffix)-\(base)"
                }
            }
            return "2-99-\(base)"
        }

        // Cặp BE/FE → nhóm 1
        let beFePrefixes = ["BE_", "FE_", "TICKET_MODULE", "HOME_MODULE", "[Expense]"]
        let isBeFe = beFePrefixes.contains { rel.hasPrefix($0) }
            || name.contains("microservice-expense") || name.contains("subapp-expense")
            || name.contains("microservice-pulse") || name.contains("subapp-ticket")
            || name.contains("microservice-ticket") || name.contains("subapp-time")
            || name.contains("microservice-time")
        if isBeFe {
            // Group by module: time, home, ticket, expense
            if rel.contains("TIME") || name.contains("-time") { return "1-00-time-\(name)" }
            if rel.contains("HOME") || name.contains("-pulse") { return "1-01-home-\(name)" }
            if rel.contains("TICKET") || name.contains("-ticket") { return "1-02-ticket-\(name)" }
            if rel.contains("Expense") || name.contains("expense") { return "1-03-expense-\(name)" }
            return "1-99-\(name)"
        }

        // Đơn lẻ → nhóm 0
        return "0-\(name)"
    }

    var behindTotal: Int {
        repos.reduce(0) { if case .behind(let n) = $1.state { return $0 + n }; return $0 }
    }

    private func run(only: (Repo) -> Bool = { _ in true },
                     _ work: @escaping @Sendable (String) -> RepoState) {
        busy = true
        for i in repos.indices where only(repos[i]) { repos[i].state = .working }
        let paths = repos.filter(only).map(\.id)
        Task {
            await withTaskGroup(of: (String, RepoState).self) { group in
                for path in paths {
                    group.addTask { (path, work(path)) }
                }
                for await (path, st) in group {
                    if let i = repos.firstIndex(where: { $0.id == path }) {
                        repos[i].state = st
                        repos[i].branch = git(path, ["branch", "--show-current"]).1
                    }
                }
            }
            busy = false
        }
    }

    nonisolated static func status(_ d: String) -> RepoState {
        if git(d, ["rev-parse", "-q", "--verify", "@{u}"]).0 != 0 { return .noUpstream }
        let n = Int(git(d, ["rev-list", "--count", "HEAD..@{u}"]).1) ?? 0
        if n == 0 { return .upToDate }
        if !git(d, ["status", "--porcelain", "--untracked-files=no"]).1.isEmpty { return .dirty(n) }
        return .behind(n)
    }

    func fetch() {
        run { d in
            let (rc, out) = git(d, ["fetch", "--all", "--prune", "-q"])
            if rc != 0 {
                return .error(out.contains("not found") ? "Repo không tồn tại" : "Fetch lỗi")
            }
            return Model.status(d)
        }
    }

    func pull() {
        run { d in
            let (rc, out) = git(d, ["fetch", "--all", "--prune", "-q"])
            if rc != 0 {
                return .error(out.contains("not found") ? "Repo không tồn tại" : "Fetch lỗi")
            }
            let st = Model.status(d)
            guard case .behind(let n) = st else { return st }
            if git(d, ["merge", "--ff-only", "-q", "@{u}"]).0 != 0 { return .error("Lệch nhánh, pull tay") }
            return .pulled(n)
        }
    }

    // Nhánh b đã merge vào nhánh chính m: merge thêm không đổi gì (merge thường, squash),
    // hoặc mọi commit đã có trong m theo patch (rebase, cherry-pick).
    nonisolated static func merged(_ d: String, _ b: String, into m: String) -> Bool {
        let (rc, tree) = git(d, ["merge-tree", "--write-tree", m, b])
        if rc == 0, tree == git(d, ["rev-parse", m + "^{tree}"]).1 { return true }
        let (rc2, cherry) = git(d, ["cherry", m, b])
        return rc2 == 0 && !cherry.split(separator: "\n").contains { $0.hasPrefix("+") }
    }

    // 1:1 cho repo mobile: pull dev/dev_new/production, chuyển về production,
    // xoá worktree phụ và nhánh local khác (chỉ local; nhánh chưa merge và chưa push thì giữ).
    func syncMobile() {
        run(only: { $0.name.hasPrefix(mobilePrefix) }) { d in
            let (rc, out) = git(d, ["fetch", "--all", "--prune", "-q"])
            if rc != 0 {
                return .error(out.contains("not found") ? "Repo không tồn tại" : "Fetch lỗi")
            }
            if !git(d, ["status", "--porcelain", "--untracked-files=no"]).1.isEmpty {
                return .warn("Có thay đổi local, bỏ qua")
            }
            let hasLocal = { (b: String) in git(d, ["rev-parse", "-q", "--verify", "refs/heads/" + b]).0 == 0 }
            let mains = mainBranches.filter {
                git(d, ["rev-parse", "-q", "--verify", "refs/remotes/origin/" + $0]).0 == 0
            }
            guard mains.contains("production") else { return .error("Không có origin/production") }
            let sw = hasLocal("production") ? ["switch", "-q", "production"]
                : ["switch", "-q", "-c", "production", "--track", "origin/production"]
            if git(d, sw).0 != 0 { return .error("Không chuyển được production") }

            var notes: [String] = []
            // Worktree phụ: không force, worktree còn thay đổi thì giữ.
            let wts = git(d, ["worktree", "list", "--porcelain"]).1
                .split(separator: "\n").filter { $0.hasPrefix("worktree ") }.map { String($0.dropFirst(9)) }
            var wtRemoved = 0
            for wt in wts.dropFirst() {
                if git(d, ["worktree", "remove", wt]).0 == 0 { wtRemoved += 1 }
                else { notes.append("giữ worktree \((wt as NSString).lastPathComponent)") }
            }
            git(d, ["worktree", "prune"])

            // Pull nhánh chính, chỉ fast-forward.
            for b in mains {
                let ok = b == "production"
                    ? git(d, ["merge", "--ff-only", "-q", "origin/production"]).0 == 0
                    : git(d, ["fetch", "-q", "origin", "\(b):\(b)"]).0 == 0
                if ok { git(d, ["branch", "-q", "-u", "origin/" + b, b]) }
                else { notes.append("\(b) lệch, pull tay") }
            }

            // Nhánh local khác: xoá nếu đã merge vào nhánh chính hoặc mọi commit đã có trên remote.
            var deleted = 0
            for b in git(d, ["for-each-ref", "--format=%(refname:short)", "refs/heads"]).1.split(separator: "\n").map(String.init)
            where !mainBranches.contains(b) {
                let pushed = git(d, ["rev-list", "--count", b, "--not", "--remotes"]).1 == "0"
                if !pushed && !mains.contains(where: { Model.merged(d, b, into: "origin/" + $0) }) {
                    notes.append("giữ \(b) (chưa merge)")
                } else if git(d, ["branch", "-q", "-D", b]).0 == 0 { deleted += 1 }
                else { notes.append("không xoá được \(b)") }
            }
            let summary = "1:1 xong, xoá \(deleted) nhánh, \(wtRemoved) worktree"
            return notes.isEmpty ? .synced(summary) : .warn(summary + " · " + notes.joined(separator: ", "))
        }
    }
}

struct ContentView: View {
    @StateObject var m = Model()
    @State var confirm11 = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text("\(m.repos.count) repo").font(.title2.bold())
                    Text(m.behindTotal > 0 ? "\(m.behindTotal) commit đang chờ pull" : root)
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if m.busy { ProgressView().controlSize(.small) }
                Button("Fetch") { m.fetch() }.disabled(m.busy)
                Button("Pull") { m.pull() }.disabled(m.busy).buttonStyle(.borderedProminent)
                Button("1:1") { confirm11 = true }.disabled(m.busy)
                    .help("Repo mobile: pull dev/dev_new/production, về production, xoá worktree và nhánh phụ local")
                    .confirmationDialog("1:1 cho các repo mobile?", isPresented: $confirm11) {
                        Button("Chạy 1:1", role: .destructive) { m.syncMobile() }
                    } message: {
                        Text("Pull dev, dev_new, production; chuyển về production; xoá worktree phụ và nhánh phụ ở local. Nhánh có commit chưa push và worktree còn thay đổi sẽ được giữ.")
                    }
            }
            .padding()
            Divider()
            List(m.repos) { r in
                HStack {
                    Image(systemName: r.state.icon).foregroundStyle(r.state.color)
                    VStack(alignment: .leading) {
                        Text(r.name).font(.body.weight(.medium))
                        Text(r.branch).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(r.state.label).foregroundStyle(r.state.color).font(.callout)
                }
                .padding(.vertical, 2)
            }
        }
        .frame(minWidth: 520, minHeight: 480)
        .onAppear { m.fetch() }
    }
}

@main
struct PullAllReposApp: App {
    var body: some Scene {
        WindowGroup("Pull All Repos") { ContentView() }
    }
}
