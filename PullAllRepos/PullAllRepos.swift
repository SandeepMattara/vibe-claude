import SwiftUI

// Giao diện fetch/pull toàn bộ git repo trong ~/Desktop/Terralogic.
// Pull chỉ fast-forward; repo có thay đổi chưa commit thì bỏ qua.

let root = NSHomeDirectory() + "/Desktop/Terralogic"
// Repo không còn trên GitHub, bỏ khỏi danh sách.
let excluded: Set<String> = ["blazeup-mobile-expense-lib-old"]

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

    var label: String {
        switch self {
        case .idle: return "—"
        case .working: return "Đang chạy…"
        case .upToDate: return "Mới nhất"
        case .behind(let n): return "Chờ pull \(n)"
        case .pulled(let n): return "Đã pull \(n)"
        case .dirty(let n): return "Có thay đổi local (chờ \(n))"
        case .noUpstream: return "Không có upstream"
        case .error(let m): return m
        }
    }
    var icon: String {
        switch self {
        case .upToDate, .pulled: return "checkmark.circle.fill"
        case .behind: return "arrow.down.circle.fill"
        case .dirty, .noUpstream: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        default: return "circle"
        }
    }
    var color: Color {
        switch self {
        case .upToDate, .pulled: return .green
        case .behind: return .blue
        case .dirty, .noUpstream: return .orange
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
        let fm = FileManager.default
        let dirs = (try? fm.contentsOfDirectory(atPath: root)) ?? []
        repos = dirs.sorted().filter { !excluded.contains($0) }.map { root + "/" + $0 }
            .filter { fm.fileExists(atPath: $0 + "/.git") }
            .map { Repo(id: $0, branch: git($0, ["branch", "--show-current"]).1) }
    }

    var behindTotal: Int {
        repos.reduce(0) { if case .behind(let n) = $1.state { return $0 + n }; return $0 }
    }

    private func run(_ work: @escaping @Sendable (String) -> RepoState) {
        busy = true
        for i in repos.indices { repos[i].state = .working }
        let paths = repos.map(\.id)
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
}

struct ContentView: View {
    @StateObject var m = Model()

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
