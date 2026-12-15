import 'dart:io';

import 'package:flutter/foundation.dart';

import 'blazeup_api.dart';
import 'github_api.dart';
import 'http_util.dart';
import 'members.dart';
import 'store.dart';

const kDefaultRepos = '''
blazeup-mobile-app:dev
blazeup-mobile-common-widgets:dev_new
blazeup-mobile-expense:dev
blazeup-mobile-expense-lib:dev
blazeup-mobile-messaging:dev
blazeup-mobile-messaging-lib:dev
blazeup-mobile-vms-attendance-lib:dev
blazeup-mobile-support:dev
blazeup-mobile-support-lib:dev
blazeup-mobile-clockin-clockout-lib:dev''';

/// Repo mới thêm sau này: tự bổ sung một lần vào danh sách đã lưu của người dùng.
const _kAutoAddRepos = [
  'blazeup-mobile-support',
  'blazeup-mobile-support-lib',
  'blazeup-mobile-clockin-clockout-lib',
];

/// Nhóm (project) mặc định khi người dùng chưa lưu nhóm khác.
const kDefaultProjectName = 'Blazeup - Mobile App';

const kFallbackTypes = ['Bug', 'Feature', 'Enhancement', 'Story', 'Epic'];

/// Nhóm · Priority · Type · Assignee dùng khi tạo task.
class MergeMeta {
  MergeMeta({
    this.projectId,
    this.statusId,
    this.priorityId,
    this.type = 'Bug',
    this.assignee,
    this.milestoneId,
  });
  String? projectId;
  String? statusId;
  String? priorityId;
  String type;
  Person? assignee;
  String? milestoneId;

  MergeMeta copy() => MergeMeta(
    projectId: projectId,
    statusId: statusId,
    priorityId: priorityId,
    type: type,
    assignee: assignee,
    milestoneId: milestoneId,
  );
}

/// Danh sách chọn của 1 project (status / priority / type).
class ProjectOptions {
  ProjectOptions(this.statuses, this.priorities, this.types);
  final List<Taxonomy> statuses;
  final List<Taxonomy> priorities;
  final List<String> types;

  String? get defaultStatusId =>
      (statuses.where((x) => x.isDefault).firstOrNull ?? statuses.firstOrNull)
          ?.id;

  /// High (không phải Highest) → bất kỳ "high" → mặc định của project.
  String? get highPriorityId =>
      (priorities
                  .where(
                    (p) =>
                        p.name.toLowerCase().contains('high') &&
                        !p.name.toLowerCase().contains('highest'),
                  )
                  .firstOrNull ??
              priorities
                  .where((p) => p.name.toLowerCase().contains('high'))
                  .firstOrNull ??
              priorities.where((p) => p.isDefault).firstOrNull)
          ?.id;

  String get bugType => types.firstWhere(
    (t) => t.toLowerCase() == 'bug',
    orElse: () => types.first,
  );
}

enum MergeStep { working, done, failed }

/// Kết quả đã làm cho 1 nhánh: giữ lại để bấm lại không tạo task trùng.
class MergeRecord {
  MergeRecord({
    this.taskNumber,
    this.taskTitle,
    this.prUrl,
    this.merged = false,
    this.ownPr = false,
    this.createdAt,
  });
  String? taskNumber;

  /// Title của task (dùng cho commit message khi merge).
  String? taskTitle;
  String? prUrl;
  bool merged;

  /// PR do mình tự tạo (draft từ /blazeup:pr-ready): app chỉ gắn task, giữ title.
  bool ownPr;

  /// Thời điểm tạo task (để lọc báo cáo theo ngày).
  DateTime? createdAt;

  int? get prNumber =>
      prUrl == null ? null : int.tryParse(prUrl!.split('/').last);

  Map<String, dynamic> toJson() => {
    'task': taskNumber,
    'title': taskTitle,
    'pr': prUrl,
    'merged': merged,
    if (ownPr) 'ownPr': true,
    if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
  };
  static MergeRecord fromJson(Map m) => MergeRecord(
    taskNumber: str(m['task']),
    taskTitle: str(m['title']),
    prUrl: str(m['pr']),
    merged: m['merged'] == true,
    ownPr: m['ownPr'] == true,
    createdAt: m['createdAt'] != null
        ? DateTime.tryParse(m['createdAt'] as String)
        : null,
  );
}

class AppState extends ChangeNotifier {
  static const _settingsKey = 'settings';
  static const _recordsKey = 'merge_records';
  static const _sentReportsKey = 'sent_reports';

  /// Báo cáo đã gởi thành công: khoá = danh sách URL PR (đã sort) → lúc gởi.
  final Map<String, DateTime> sentReports = {};

  static String reportKey(Iterable<String> prUrls) =>
      (prUrls.toList()..sort()).join('|');

  DateTime? reportSentAt(Iterable<String> prUrls) =>
      sentReports[reportKey(prUrls)];

  Future<void> markReportSent(Iterable<String> prUrls) async {
    sentReports[reportKey(prUrls)] = DateTime.now();
    // Chỉ giữ 60 báo cáo gần nhất.
    if (sentReports.length > 60) {
      final old = sentReports.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      for (final e in old.take(sentReports.length - 60)) {
        sentReports.remove(e.key);
      }
    }
    notifyListeners();
    await Store.writeJson(_sentReportsKey, {
      for (final e in sentReports.entries) e.key: e.value.toIso8601String(),
    });
  }

  final blazeup = BlazeupApi();

  String githubToken = '';
  String githubLogin = '';
  String branchHandle = '';
  String reposText = kDefaultRepos;
  String defaultProjectId = '';
  String _savedPriorityId = '';
  String _savedType = '';
  String _savedAssigneeId = '';
  String _savedAssigneeName = '';
  String _savedMilestoneId = '';

  /// Mặc định cho mọi lần Merge.
  MergeMeta defaults = MergeMeta();
  List<Taxonomy> projects = [];
  final Map<String, ProjectOptions> _options = {};
  bool defaultsLoading = false;
  String? defaultsError;

  /// Trạng thái merge đang chạy theo nhánh (key) + lỗi nếu có.
  final Map<String, MergeStep> mergeSteps = {};
  final Map<String, String> mergeErrors = {};

  bool ready = false;
  bool loading = false;
  List<PendingBranch> branches = [];
  List<String> errors = [];
  final Map<String, MergeRecord> records = {};

  List<RepoConfig> get repos => reposText
      .split('\n')
      .map(RepoConfig.parse)
      .whereType<RepoConfig>()
      .toList();

  String get effectiveHandle => branchHandle.trim().isNotEmpty
      ? branchHandle.trim()
      : blazeup.email.split('@').first;

  /// Token lấy tự động từ `gh auth token` (máy tính đã đăng nhập gh).
  String ghCliToken = '';

  String get effectiveGithubToken =>
      githubToken.isNotEmpty ? githubToken : ghCliToken;

  bool get usingGhCli => githubToken.isEmpty && ghCliToken.isNotEmpty;

  bool get hasGithub => effectiveGithubToken.isNotEmpty;

  // ---------------- Member dùng chung máy ----------------

  static const _membersKey = 'members';

  /// Member đã thêm bằng nút "+": token mã hoá bằng PIN của từng người.
  final List<MemberProfile> members = [];

  /// Thêm (hoặc thay) member: kiểm token với GitHub rồi lưu (kho bảo mật
  /// của máy, không PIN).
  Future<MemberProfile> addMember(String token) async {
    token = token.trim();
    final login = await GithubApi(token).login();
    if (login.isEmpty) throw ApiException('Token không đọc được tài khoản');
    if (login.toLowerCase() == githubLogin.toLowerCase()) {
      throw ApiException('Đây là tài khoản của bạn, không thêm làm member');
    }
    final p = MemberProfile(login: login, token: token);
    members
      ..removeWhere((m) => m.login.toLowerCase() == login.toLowerCase())
      ..add(p);
    await _saveMembers();
    notifyListeners();
    return p;
  }

  /// Member cũ vừa mở bằng PIN cũ: lưu token thẳng, lần sau không hỏi PIN.
  Future<void> dropMemberPin(String login, String token) async {
    final i = members.indexWhere(
      (m) => m.login.toLowerCase() == login.toLowerCase(),
    );
    if (i < 0) return;
    members[i] = MemberProfile(login: members[i].login, token: token);
    await _saveMembers();
    notifyListeners();
  }

  Future<void> removeMember(String login) async {
    members.removeWhere((m) => m.login == login);
    await _saveMembers();
    notifyListeners();
  }

  Future<void> _saveMembers() => Store.writeJson(_membersKey, {
    'list': [for (final m in members) m.toJson()],
  });

  /// Trên Mac/Windows/Linux: đọc token của GitHub CLI nếu có, không cần dán.
  Future<void> loadGhCliToken() async {
    if (!(Platform.isMacOS || Platform.isWindows || Platform.isLinux)) return;
    final candidates = Platform.isWindows
        ? _windowsGhCandidates()
        : const [
            '/opt/homebrew/bin/gh',
            '/usr/local/bin/gh',
            '/usr/bin/gh',
            'gh',
          ];
    for (final gh in candidates) {
      try {
        if (gh.contains(Platform.pathSeparator) && !File(gh).existsSync()) {
          continue;
        }
        final r = await Process.run(gh, [
          'auth',
          'token',
        ], runInShell: Platform.isWindows);
        final t = r.exitCode == 0 ? (r.stdout as String).trim() : '';
        if (t.isEmpty) continue;
        ghCliToken = t;
        if (githubLogin.isEmpty) {
          try {
            githubLogin = await GithubApi(t).login();
          } catch (_) {}
        }
        return;
      } catch (_) {}
    }
  }

  /// Các vị trí cài GitHub CLI hay gặp trên Windows (khi PATH chưa có `gh`).
  List<String> _windowsGhCandidates() {
    final env = Platform.environment;
    final sep = Platform.pathSeparator;
    final paths = <String>[];
    void add(String? base, List<String> parts) {
      if (base == null || base.isEmpty) return;
      paths.add([base, ...parts].join(sep));
    }

    add(env['ProgramFiles'], ['GitHub CLI', 'gh.exe']);
    add(env['ProgramW6432'], ['GitHub CLI', 'gh.exe']);
    add(env['ProgramFiles(x86)'], ['GitHub CLI', 'gh.exe']);
    add(env['LOCALAPPDATA'], ['Programs', 'GitHub CLI', 'gh.exe']);
    add(env['LOCALAPPDATA'], ['Microsoft', 'WinGet', 'Links', 'gh.exe']);
    add(env['ChocolateyInstall'], ['bin', 'gh.exe']);
    add(env['ProgramData'], ['chocolatey', 'bin', 'gh.exe']);
    add(env['SCOOP'], ['shims', 'gh.exe']);
    add(env['USERPROFILE'], ['scoop', 'shims', 'gh.exe']);
    return [...paths, 'gh'];
  }

  Future<void> init() async {
    final s = await Store.readJson(_settingsKey);
    githubToken = str(s['githubToken']) ?? '';
    githubLogin = str(s['githubLogin']) ?? '';
    branchHandle = str(s['branchHandle']) ?? '';
    reposText = str(s['repos']) ?? kDefaultRepos;
    // Bỏ tên repo sai đã lỡ lưu (repo này không tồn tại trên GitHub).
    reposText = reposText
        .split('\n')
        .where(
          (l) =>
              !l.trim().startsWith('blazeup-mobile-clockinclockout') &&
              !l.trim().contains('/blazeup-mobile-clockinclockout'),
        )
        .join('\n');
    final added = {...?(s['reposAutoAdded'] as List?)?.whereType<String>()};
    if (s['reposAddedSupport'] == true) added.add('blazeup-mobile-support');
    final autoAddPending = _kAutoAddRepos.any((r) => !added.contains(r));
    for (final r in _kAutoAddRepos) {
      if (added.contains(r)) continue;
      final has = repos.any((c) => c.name == r);
      if (!has) reposText = '${reposText.trimRight()}\n$r:dev';
    }
    defaultProjectId = str(s['projectId']) ?? '';
    _savedPriorityId = str(s['priorityId']) ?? '';
    _savedType = str(s['taskType']) ?? '';
    _savedAssigneeId = str(s['assigneeId']) ?? '';
    _savedAssigneeName = str(s['assigneeName']) ?? '';
    _savedMilestoneId = str(s['milestoneId']) ?? '';
    final sent = await Store.readJson(_sentReportsKey);
    sent.forEach((k, v) {
      final at = v is String ? DateTime.tryParse(v) : null;
      if (at != null) sentReports[k] = at;
    });
    final mem = await Store.readJson(_membersKey);
    final list = mem['list'];
    if (list is List) {
      members.addAll(
        list.map(MemberProfile.fromJson).whereType<MemberProfile>(),
      );
    }
    final r = await Store.readJson(_recordsKey);
    r.forEach((k, v) {
      if (v is Map) records[k] = MergeRecord.fromJson(v);
    });
    await Future.wait([blazeup.restore(), loadGhCliToken()]);
    if (autoAddPending) await saveSettings();
    ready = true;
    notifyListeners();
  }

  Future<void> saveSettings() async {
    await Store.writeJson(_settingsKey, {
      'githubToken': githubToken,
      'githubLogin': githubLogin,
      'branchHandle': branchHandle,
      'repos': reposText,
      'reposAutoAdded': _kAutoAddRepos,
      'projectId': defaultProjectId,
      'priorityId': _savedPriorityId,
      'taskType': _savedType,
      'assigneeId': _savedAssigneeId,
      'assigneeName': _savedAssigneeName,
      'milestoneId': _savedMilestoneId,
    });
    notifyListeners();
  }

  Future<void> saveRecord(String key, MergeRecord r) async {
    records[key] = r;
    await Store.writeJson(
      _recordsKey,
      records.map((k, v) => MapEntry(k, v.toJson())),
    );
    notifyListeners();
  }

  /// Nhánh còn phải tạo task/PR: chưa có record, hoặc PR của vòng trước đã
  /// merge xong mà nhánh lại còn commit mới.
  bool needsTask(PendingBranch b) {
    final r = records[b.key];
    if (r == null || r.prUrl == null) return true;
    return isNewRound(b, r);
  }

  /// Record đang giữ là của vòng trước đã merge xong (app tự merge, hoặc merge
  /// tay trên GitHub) → nhánh bước sang vòng mới: task + PR mới.
  ///
  /// Chỉ tin vào chính PR đang lưu: nếu chỉ dựa vào cờ `merged` của record thì
  /// ngay sau khi merge vòng 2, nhánh (dữ liệu còn cũ) lại bị coi là vòng mới.
  /// PR bị đóng mà không merge cũng tính là xong vòng — phần việc đó phải có
  /// task + PR mới.
  static bool isNewRound(PendingBranch b, MergeRecord r) {
    final n = r.prNumber;
    if (n == null) return false;
    return b.mergedPrNumbers.contains(n) || b.closedPrNumbers.contains(n);
  }

  void changed() => notifyListeners();

  Future<void> logout() async {
    await blazeup.logout();
    branches = [];
    notifyListeners();
  }

  /// Quét mọi repo, lấy nhánh của mình đang chờ merge.
  /// Trạng thái duyệt của các PR đang mở, theo URL PR (1 lượt GraphQL).
  Map<String, ReviewPr> prStatus = {};

  /// Đọc lại trạng thái duyệt PR; lỗi thì giữ bản cũ.
  Future<void> refreshPrStatus() async {
    if (!hasGithub) return;
    try {
      final prs = await GithubApi(effectiveGithubToken).openPrs(repos);
      prStatus = {for (final p in prs) p.url: p};
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (!hasGithub || loading) return;
    loading = true;
    errors = [];
    notifyListeners();
    final gh = GithubApi(effectiveGithubToken);
    final handle = effectiveHandle;
    final found = <PendingBranch>[];
    await Future.wait(
      repos.map((repo) async {
        try {
          found.addAll(await gh.pendingBranches(repo, handle));
        } catch (e) {
          errors.add('${repo.name}: $e');
        }
      }),
    );
    // Hết hạn mức: 10 repo báo cùng 1 lỗi → gom thành 1 dòng kèm giờ mở lại.
    if (errors.isNotEmpty &&
        errors.every((e) => e.toLowerCase().contains('rate limit'))) {
      final reset = await gh.rateLimitReset();
      String two(int v) => v.toString().padLeft(2, '0');
      errors = [
        'GitHub tạm khoá vì gọi API quá nhiều (5.000 lượt/giờ, dùng chung với '
            'gh trên máy). ${reset == null ? 'Thử lại sau ít phút.' : 'Mở lại lúc ${two(reset.hour)}:${two(reset.minute)}.'}',
      ];
    }
    found.sort(
      (a, b) =>
          (b.lastDate ?? DateTime(0)).compareTo(a.lastDate ?? DateTime(0)),
    );
    branches = found;
    // Case 3: nhánh đã merge lần trước nhưng có commit mới → reset để tạo task/PR mới.
    for (final b in found) {
      final rec = records[b.key];
      if (rec != null && rec.merged == true) {
        rec.merged = false;
        rec.prUrl = null;
        rec.taskNumber = null;
        rec.taskTitle = null;
      }
    }
    await refreshPrStatus();
    loading = false;
    notifyListeners();
  }

  // ---------------- Mặc định tạo task ----------------

  String projectName(String? id) =>
      projects.where((p) => p.id == id).firstOrNull?.name ?? '…';

  /// Milestone mặc định (đang chọn ở trang chính, hoặc đã lưu).
  String? get defaultMilestoneId {
    final id = defaults.milestoneId ?? _savedMilestoneId;
    return id.isEmpty ? null : id;
  }

  /// Milestone của project (bỏ cái đã đóng/hoàn thành).
  List<Taxonomy> milestonesOf(String? projectId) {
    final all =
        projects.where((p) => p.id == projectId).firstOrNull?.milestones ??
        const <Taxonomy>[];
    return all.where((m) {
      final st = (m.status ?? '').toUpperCase();
      return !st.contains('COMPLET') && !st.contains('CLOSE');
    }).toList();
  }

  String? milestoneName(String? projectId, String? id) => id == null
      ? null
      : projects
            .where((p) => p.id == projectId)
            .firstOrNull
            ?.milestones
            .where((m) => m.id == id)
            .firstOrNull
            ?.name;

  Future<ProjectOptions> optionsFor(String projectId) async {
    final cached = _options[projectId];
    if (cached != null) return cached;
    final r = await Future.wait([
      blazeup.settings('STATUS', projectId),
      blazeup.settings('PRIORITY', projectId),
      blazeup.settings('TASK_TYPE', projectId),
    ]);
    final types = r[2].map((t) => t.name).toSet().toList();
    final o = ProjectOptions(
      r[0],
      r[1],
      types.isEmpty ? kFallbackTypes : types,
    );
    _options[projectId] = o;
    return o;
  }

  ProjectOptions? cachedOptions(String? projectId) =>
      projectId == null ? null : _options[projectId];

  /// Tải project + giá trị mặc định (đã lưu, hoặc High / Bug / tôi).
  Future<void> loadDefaults() async {
    if (defaultsLoading || !blazeup.isLoggedIn) return;
    defaultsLoading = true;
    defaultsError = null;
    notifyListeners();
    try {
      if (projects.isEmpty) {
        projects = await blazeup.projects()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
      }
      String? pid = projects.any((p) => p.id == defaultProjectId)
          ? defaultProjectId
          : null;
      pid ??= projects
          .where(
            (p) =>
                p.name.trim().toLowerCase() ==
                kDefaultProjectName.toLowerCase(),
          )
          .firstOrNull
          ?.id;
      pid ??= projects
          .where(
            (p) => RegExp(
              r'blazeup.*mobile',
              caseSensitive: false,
            ).hasMatch(p.name),
          )
          .firstOrNull
          ?.id;
      pid ??= projects.firstOrNull?.id;
      if (pid == null) throw ApiException('Không có project nào');
      final o = await optionsFor(pid);
      defaults = MergeMeta(
        projectId: pid,
        statusId: o.defaultStatusId,
        priorityId: o.priorities.any((p) => p.id == _savedPriorityId)
            ? _savedPriorityId
            : o.highPriorityId,
        type: o.types.contains(_savedType) ? _savedType : o.bugType,
        milestoneId: milestonesOf(pid).any((m) => m.id == _savedMilestoneId)
            ? _savedMilestoneId
            : null,
        assignee: _savedAssigneeId.isNotEmpty
            ? Person(_savedAssigneeId, _savedAssigneeName)
            : blazeup.me,
      );
    } catch (e) {
      defaultsError = 'Không tải được mặc định: $e';
    } finally {
      defaultsLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveDefaults(MergeMeta m) async {
    defaults = m.copy();
    defaultProjectId = m.projectId ?? '';
    _savedPriorityId = m.priorityId ?? '';
    _savedType = m.type;
    _savedMilestoneId = m.milestoneId ?? '';
    final isMe = m.assignee?.id == blazeup.me?.id;
    _savedAssigneeId = isMe ? '' : (m.assignee?.id ?? '');
    _savedAssigneeName = isMe ? '' : (m.assignee?.name ?? '');
    await saveSettings();
  }

  // ---------------- Merge ----------------

  static String _toHtml(String text) {
    String esc(String v) => v
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
    return text
        .split('\n')
        .map((l) => l.trim().isEmpty ? '<p><br></p>' : '<p>${esc(l)}</p>')
        .join();
  }

  /// Tạo task (nếu chưa có) rồi tạo/cập nhật PR với title = mã task.
  /// Bấm lại sau lỗi sẽ không tạo task trùng.
  Future<bool> mergeBranch(
    PendingBranch b, {
    String? title,
    String? description,
    MergeMeta? meta,
  }) async {
    final m = meta ?? defaults;
    mergeSteps[b.key] = MergeStep.working;
    mergeErrors.remove(b.key);
    notifyListeners();
    final old = records[b.key];
    try {
      if (m.projectId == null || m.assignee == null) {
        throw ApiException('Chưa có mặc định (nhóm / assignee)');
      }
      final gh = GithubApi(effectiveGithubToken);
      // Đọc lại nhánh ngay trước khi tạo task: danh sách trong app có thể cũ
      // (vừa push thêm commit) nên mô tả task sẽ thiếu commit.
      final fresh = await _reload(gh, b);
      // PR của vòng trước đã merge, hoặc bị đóng mà không merge → vòng mới:
      // task mới + PR mới, thay vì sửa lại PR cũ.
      final rec = (old == null || isNewRound(fresh, old)) ? MergeRecord() : old;
      final t = (title ?? fresh.defaultTitle).trim();
      final d = (description ?? fresh.defaultDescription).trim();
      if (t.isEmpty) throw ApiException('Title trống');
      if (rec.taskNumber == null) {
        final task = await blazeup.createTask(
          title: t,
          description: _toHtml(d),
          projectId: m.projectId!,
          statusId: m.statusId,
          priorityId: m.priorityId,
          taskType: m.type,
          assigneeId: m.assignee!.id,
          milestoneId: m.milestoneId,
        );
        rec.taskNumber = task.taskNumber;
        rec.taskTitle = t;
        rec.createdAt = DateTime.now();
        await saveRecord(b.key, rec);
      }
      final body = d.isEmpty ? t : '$t\n\n$d';
      if (fresh.hasOwnPr) {
        // PR tự tạo (vd /blazeup:pr-ready): giữ title + nội dung, chỉ chèn mã task.
        final own = fresh.openPrBody ?? '';
        final task = rec.taskNumber!;
        rec.prUrl = own.contains(task)
            ? fresh.openPrUrl!
            : await gh.updatePullRequest(
                repo: fresh.repo,
                prUrl: fresh.openPrUrl!,
                title: fresh.openPrTitle!.trim(),
                body: own.trim().isEmpty
                    ? 'Task: $task'
                    : 'Task: $task\n\n$own',
              );
      } else {
        rec.prUrl = fresh.openPrUrl != null
            ? await gh.updatePullRequest(
                repo: fresh.repo,
                prUrl: fresh.openPrUrl!,
                title: rec.taskNumber!,
                body: body,
              )
            : await gh.createPullRequest(
                repo: fresh.repo,
                branch: fresh.branch,
                title: rec.taskNumber!,
                body: body,
              );
      }
      // PR draft (vd từ /blazeup:pr-ready) → chuyển Ready for review luôn để
      // member thấy trong tab Approve và duyệt.
      if (fresh.openPrDraft && rec.prNumber != null) {
        await gh.markReadyIfDraft(repo: fresh.repo, number: rec.prNumber!);
      }
      rec.ownPr = fresh.hasOwnPr;
      await saveRecord(b.key, rec);
      mergeSteps[b.key] = MergeStep.done;
      notifyListeners();
      await refreshPrStatus(); // PR mới → hiện "Đang chờ member approve"
      return true;
    } catch (e) {
      mergeSteps[b.key] = MergeStep.failed;
      mergeErrors[b.key] = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Đọc lại 1 nhánh từ GitHub; lỗi hoặc nhánh hết commit thì giữ bản cũ.
  Future<PendingBranch> _reload(GithubApi gh, PendingBranch b) async {
    try {
      final fresh = await gh.pendingBranch(b.repo, b.branch);
      if (fresh == null) return b;
      final i = branches.indexWhere((x) => x.key == b.key);
      if (i >= 0) {
        branches[i] = fresh;
        notifyListeners();
      }
      return fresh;
    } catch (_) {
      return b;
    }
  }

  /// Commit message mặc định khi merge: "TASK-ID title-task".
  String mergeTitleFor(PendingBranch b) {
    final r = records[b.key];
    return '${r?.taskNumber ?? ''} ${r?.taskTitle ?? b.defaultTitle}'.trim();
  }

  /// Extended: "TASK-ID Merge pull request #N from owner/branch".
  String mergeMessageFor(PendingBranch b) {
    final r = records[b.key];
    return '${r?.taskNumber ?? ''} Merge pull request #${r?.prNumber ?? ''} '
            'from ${b.repo.owner}/${b.branch}'
        .trim();
  }

  /// Merge PR trên GitHub với commit message tự đặt.
  Future<bool> mergeOnGithub(
    PendingBranch b, {
    required String title,
    required String message,
  }) async {
    final rec = records[b.key];
    final number = rec?.prNumber;
    if (rec == null || number == null) return false;
    mergeSteps[b.key] = MergeStep.working;
    mergeErrors.remove(b.key);
    notifyListeners();
    try {
      await GithubApi(effectiveGithubToken).mergePullRequest(
        repo: b.repo,
        number: number,
        title: title,
        message: message,
      );
      rec.merged = true;
      await saveRecord(b.key, rec);
      mergeSteps[b.key] = MergeStep.done;
      notifyListeners();
      return true;
    } catch (e) {
      mergeSteps[b.key] = MergeStep.failed;
      mergeErrors[b.key] = e.toString();
      notifyListeners();
      return false;
    }
  }
}
