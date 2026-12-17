import 'dart:convert';

import 'package:http/http.dart' as http;

import 'http_util.dart';

class RepoConfig {
  RepoConfig(this.owner, this.name, this.base);
  final String owner;
  final String name;

  /// Nhánh gốc mà PR merge vào (dev / dev_new).
  final String base;

  String get fullName => '$owner/$name';

  /// Dòng cấu hình: `blazeup-mobile-app:dev` hoặc `owner/repo:dev`.
  static RepoConfig? parse(String line, {String defaultOwner = 'blazeupai'}) {
    final l = line.trim();
    if (l.isEmpty || l.startsWith('#')) return null;
    final parts = l.split(':');
    final repo = parts.first.trim();
    final base = parts.length > 1 && parts[1].trim().isNotEmpty
        ? parts[1].trim()
        : 'dev';
    final slash = repo.indexOf('/');
    if (slash > 0) {
      return RepoConfig(
        repo.substring(0, slash),
        repo.substring(slash + 1),
        base,
      );
    }
    return RepoConfig(defaultOwner, repo, base);
  }

  @override
  String toString() => '$fullName:$base';
}

/// Nhánh production mà nút "1:1" đồng bộ tới.
const kProductionBranch = 'production';

/// Trạng thái "1:1" của một repo: dev (dev_new) so với production.
class SyncStatus {
  SyncStatus({
    required this.repo,
    required this.aheadBy,
    this.changedFiles = 0,
    this.prNumber,
    this.prUrl,
    this.prDraft = false,
    this.approvers = const {},
    this.changesRequested = false,
  });
  final RepoConfig repo;

  /// Số commit dev đi trước production (0 = đã 1:1).
  final int aheadBy;

  /// Số file khác nhau giữa hai nhánh (0 = cùng nội dung).
  final int changedFiles;
  final int? prNumber;
  final String? prUrl;
  final bool prDraft;
  final Set<String> approvers;
  final bool changesRequested;

  bool get inSync => aheadBy == 0 || changedFiles == 0 && prNumber == null;
  bool get hasPr => prNumber != null;
  bool get approved => hasPr && approvers.isNotEmpty && !changesRequested;
}

class CommitInfo {
  CommitInfo(this.sha, this.message, this.date);
  final String sha;
  final String message;
  final DateTime? date;

  String get subject => message.split('\n').first.trim();
  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
}

/// PR đang mở (của mình hoặc của member) cho tab PR / Approve.
class ReviewPr {
  ReviewPr({
    required this.repo,
    required this.number,
    required this.title,
    required this.url,
    required this.author,
    required this.branch,
    this.draft = false,
    this.reviewDecision,
    this.updatedAt,
    this.approvers = const {},
    this.baseBranch = '',
  });
  final RepoConfig repo;

  /// Nhánh PR merge vào (dev / dev_new, hoặc production với PR "1:1").
  final String baseBranch;
  final int number;
  final String title;
  final String url;
  final String author;
  final String branch;
  final bool draft;

  /// Kết luận duyệt của GitHub theo rule repo: APPROVED, REVIEW_REQUIRED,
  /// CHANGES_REQUESTED (null khi repo không bắt buộc review).
  final String? reviewDecision;
  final DateTime? updatedAt;

  /// Login (chữ thường) đang approve PR.
  Set<String> approvers;

  bool isBy(String login) => author.toLowerCase() == login.toLowerCase();
  bool approvedBy(String login) => approvers.contains(login.toLowerCase());
}

class PendingBranch {
  PendingBranch({
    required this.repo,
    required this.branch,
    required this.commits,
    this.totalCommits,
    this.openPrUrl,
    this.openPrTitle,
    this.openPrBody,
    this.openPrDraft = false,
    this.openPrNodeId,
    this.files = const [],
    this.mergedPrNumbers = const {},
    this.closedPrNumbers = const {},
    this.mergedPrAt,
    this.lastMergedHeadSha,
  });

  final RepoConfig repo;
  final String branch;

  /// Cũ → mới.
  final List<CommitInfo> commits;

  /// Tổng số commit mà GitHub báo (có thể lớn hơn commits.length nếu bị cắt).
  final int? totalCommits;

  final String? openPrUrl;
  final String? openPrTitle;
  final String? openPrBody;

  /// PR đang mở ở dạng draft (vd tạo bằng /blazeup:pr-ready) → phải chuyển
  /// sang "Ready for review" mới merge được.
  final bool openPrDraft;

  /// node_id GraphQL của PR đang mở (dùng cho markPullRequestReadyForReview).
  final String? openPrNodeId;

  /// PR đang mở do người dùng tự tạo (title không phải mã task app đặt).
  bool get hasOwnPr =>
      openPrUrl != null &&
      (openPrTitle ?? '').trim().isNotEmpty &&
      !isTaskNumber(openPrTitle!);

  static bool isTaskNumber(String s) =>
      RegExp(r'^[A-Za-z][A-Za-z0-9]*-\d+$').hasMatch(s.trim());

  /// File code thay đổi so với nhánh gốc: `đường dẫn (+thêm/-xoá)`.
  final List<String> files;

  /// Số PR đã merge (squash/merge/rebase).
  final Set<int> mergedPrNumbers;

  /// Số PR đã đóng nhưng không merge.
  final Set<int> closedPrNumbers;

  /// Thời điểm merge gần nhất (null nếu chưa từng merge).
  final DateTime? mergedPrAt;

  /// headSha của PR đã merge gần nhất (dùng để xác định điểm cắt squash/merge).
  final String? lastMergedHeadSha;

  String get key => '${repo.fullName}#$branch';

  DateTime? get lastDate => commits.isEmpty ? null : commits.last.date;

  /// Commits sau lần merge PR cuối cùng (nếu chưa merge = tất cả commits).
  List<CommitInfo> get commitsAfterMerge {
    if (mergedPrNumbers.isEmpty) return commits;
    if (lastMergedHeadSha != null) {
      final idx = commits.indexWhere((c) => c.sha == lastMergedHeadSha);
      return idx >= 0 ? commits.sublist(idx + 1) : commits;
    }
    if (mergedPrAt != null) {
      return commits
          .where((c) => c.date != null && c.date!.isAfter(mergedPrAt!))
          .toList();
    }
    return commits;
  }

  /// Title mặc định của task: message commit đầu tiên trên nhánh.
  /// Nếu nhánh đã có PR tự tạo thì lấy title của PR đó.
  String get defaultTitle => hasOwnPr
      ? openPrTitle!.trim()
      : (commits.isEmpty ? branch : commits.first.subject);

  /// Mô tả mặc định: chỉ nội dung code (commit + file thay đổi).
  String get defaultDescription {
    final b = StringBuffer();
    final src = commitsAfterMerge.isNotEmpty ? commitsAfterMerge : commits;
    if (src.length > 1) {
      for (final c in src) {
        b.writeln('- ${c.subject}');
      }
    } else if (src.isNotEmpty) {
      final rest = src.first.message.split('\n').skip(1).join('\n').trim();
      if (rest.isNotEmpty) b.writeln(rest);
    }
    if (files.isNotEmpty) {
      if (b.isNotEmpty) b.writeln();
      b.writeln('Files:');
      for (final f in files) {
        b.writeln('- $f');
      }
    }
    return b.toString().trim();
  }
}

class MergedPR {
  MergedPR({
    required this.title,
    required this.url,
    required this.number,
    required this.repoName,
    this.mergedAt,
    this.body,
  });
  final String title;
  final String url;
  final int number;
  final String repoName;
  final DateTime? mergedAt;
  final String? body;

  /// Dòng đầu tiên có nội dung của body PR (thường là commit message).
  String? get firstBodyLine {
    if (body == null || body!.trim().isEmpty) return null;
    return body!
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('-') && l.length > 4)
        .firstOrNull;
  }
}

class GithubApi {
  GithubApi(this.token, {http.Client? client}) : _client = client;
  final String token;
  final http.Client? _client;

  Map<String, String> get _headers => {
    'Accept': 'application/vnd.github+json',
    'Authorization': 'Bearer $token',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.https('api.github.com', path, q);

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    final uri = _uri(path, q);
    final res = _client != null
        ? await _client!.get(uri, headers: _headers).timeout(requestTimeout)
        : await http.get(uri, headers: _headers).timeout(requestTimeout);
    return decodeOrThrow(res, service: 'GitHub');
  }

  /// Login GitHub của token (kiểm tra token còn dùng được).
  Future<String> login() async {
    if (token.trim().isEmpty) {
      throw ApiException('Chưa dán token vào ô GitHub token');
    }
    dynamic j;
    try {
      j = await _get('/user');
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        throw ApiException('Token sai hoặc đã hết hạn. Tạo token mới.');
      }
      rethrow;
    }
    final login = j is Map ? str(j['login']) : null;
    if (login == null) throw ApiException('Token GitHub không hợp lệ');
    return login;
  }

  Future<List<String>> _branches(RepoConfig repo) async {
    final out = <String>[];
    for (var page = 1; page <= 20; page++) {
      final j = await _get('/repos/${repo.fullName}/branches', {
        'per_page': '100',
        'page': '$page',
      });
      if (j is! List || j.isEmpty) break;
      out.addAll(
        j.whereType<Map>().map((b) => str(b['name'])).whereType<String>(),
      );
      if (j.length < 100) break;
    }
    return out;
  }

  Future<List<Map>> _pulls(RepoConfig repo, String branch, String state) async {
    final j = await _get('/repos/${repo.fullName}/pulls', {
      'state': state,
      'head': '${repo.owner}:$branch',
      'per_page': '10',
    });
    return j is List ? j.whereType<Map>().toList() : const [];
  }

  /// Phân tích một nhánh cụ thể: trả `null` nếu không có commit nào đi trước nhánh gốc,
  /// toàn bộ commit là sync merge, hoặc nhánh đã merge xong mà không có commit mới.
  Future<PendingBranch?> pendingBranch(RepoConfig repo, String branch) async {
    // Lấy trang đầu, nếu > 250 commit thì lấy thêm trang 2
    final allCommits = <CommitInfo>[];
    int? totalCommits;
    List<dynamic>? firstFiles;
    int? aheadBy;
    for (var page = 1; page <= 2; page++) {
      final cmp = await _get(
        '/repos/${repo.fullName}/compare/${repo.base}...$branch',
        page > 1 ? {'page': '$page', 'per_page': '250'} : null,
      );
      if (cmp is! Map) return null;
      if (page == 1) {
        aheadBy = cmp['ahead_by'] is num ? (cmp['ahead_by'] as num).toInt() : 0;
        totalCommits = cmp['total_commits'] is num
            ? (cmp['total_commits'] as num).toInt()
            : aheadBy;
        firstFiles = cmp['files'] is List ? cmp['files'] as List : null;
      }
      final raw = cmp['commits'];
      if (raw is! List || raw.isEmpty) break;
      final before = allCommits.length;
      for (final c in raw.whereType<Map>()) {
        final commit = c['commit'];
        if (commit is! Map) continue;
        final author = commit['author'];
        final ci = CommitInfo(
          str(c['sha']) ?? '',
          str(commit['message']) ?? '',
          DateTime.tryParse(
            str(author is Map ? author['date'] : null) ?? '',
          )?.toLocal(),
        );
        // Tránh duplicate khi trang sau trả lại commit cũ
        if (allCommits.any((x) => x.sha == ci.sha)) break;
        allCommits.add(ci);
      }
      if (allCommits.length == before) break; // không có commit mới
      if (allCommits.length >= (totalCommits ?? 0)) break;
    }
    if ((aheadBy ?? 0) <= 0) return null;

    // Bỏ qua nhánh mà toàn bộ commit đều là merge commit (sync branch)
    if (allCommits.isNotEmpty &&
        allCommits.every((c) => c.message.startsWith('Merge '))) {
      return null;
    }

    // Lấy PR đã đóng để phân tích merge/squash
    final closed = await _pulls(repo, branch, 'closed');
    final open = await _pulls(repo, branch, 'open');

    final mergedPrNumbers = <int>{};
    final closedPrNumbers = <int>{};
    DateTime? mergedPrAt;
    // headSha của PR đã merge gần nhất (để xác định điểm cắt squash/merge)
    String? lastMergedHeadSha;

    for (final p in closed) {
      final prNum = p['number'] is num ? (p['number'] as num).toInt() : null;
      if (prNum == null) continue;
      final mergedAtStr = str(p['merged_at']);
      if (mergedAtStr != null) {
        mergedPrNumbers.add(prNum);
        final at = DateTime.tryParse(mergedAtStr)?.toLocal();
        if (at != null && (mergedPrAt == null || at.isAfter(mergedPrAt))) {
          mergedPrAt = at;
          final head = p['head'];
          lastMergedHeadSha = str(head is Map ? head['sha'] : null);
        }
      } else {
        closedPrNumbers.add(prNum);
      }
    }

    // Nếu PR đã merge: tìm commit sau điểm headSha cuối
    // (squash merge: headSha là commit cuối trong vòng đó)
    if (mergedPrNumbers.isNotEmpty) {
      List<CommitInfo> newCommits;
      if (lastMergedHeadSha != null) {
        final idx = allCommits.indexWhere((c) => c.sha == lastMergedHeadSha);
        newCommits = idx >= 0 ? allCommits.sublist(idx + 1) : allCommits;
      } else if (mergedPrAt != null) {
        newCommits = allCommits
            .where((c) => c.date != null && c.date!.isAfter(mergedPrAt!))
            .toList();
      } else {
        newCommits = [];
      }
      if (newCommits.isEmpty) return null;
    }

    return PendingBranch(
      repo: repo,
      branch: branch,
      commits: allCommits,
      totalCommits: totalCommits,
      openPrUrl: open.isEmpty ? null : str(open.first['html_url']),
      openPrTitle: open.isEmpty ? null : str(open.first['title']),
      openPrBody: open.isEmpty ? null : str(open.first['body']),
      openPrDraft: open.isNotEmpty && open.first['draft'] == true,
      openPrNodeId: open.isEmpty ? null : str(open.first['node_id']),
      files: [
        if (firstFiles != null)
          for (final f in firstFiles.whereType<Map>())
            if (str(f['filename']) != null)
              '${str(f['filename'])} (+${f['additions'] ?? 0}/-${f['deletions'] ?? 0})',
      ],
      mergedPrNumbers: mergedPrNumbers,
      closedPrNumbers: closedPrNumbers,
      mergedPrAt: mergedPrAt,
      lastMergedHeadSha: lastMergedHeadSha,
    );
  }

  /// Nhánh của mình (`<loại>/<handle>/<mô-tả>`) còn commit chưa vào nhánh gốc.
  Future<List<PendingBranch>> pendingBranches(
    RepoConfig repo,
    String handle,
  ) async {
    // Chỉ các loại nhánh harness cho phép (feature/… cũ không tính).
    final pattern = RegExp(
      '^(feat|fix|refactor|chore|docs|perf|test|hotfix|build|ci)/'
      '${RegExp.escape(handle)}/',
      caseSensitive: false,
    );
    // Bỏ qua nhánh sync production→dev (tên chứa "local-merges", "sync-prod", v.v.)
    bool isSyncBranch(String b) {
      final l = b.toLowerCase();
      return l.contains('local-merges') ||
          l.contains('sync-prod') ||
          l.contains('production-local') ||
          l.contains('merge-production');
    }

    final mine = (await _branches(
      repo,
    )).where((b) => pattern.hasMatch(b) && !isSyncBranch(b)).toList();
    final out = <PendingBranch>[];
    await Future.wait(
      mine.map((branch) async {
        final b = await pendingBranch(repo, branch);
        if (b != null) out.add(b);
      }),
    );
    out.sort(
      (a, b) =>
          (b.lastDate ?? DateTime(0)).compareTo(a.lastDate ?? DateTime(0)),
    );
    return out;
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? jsonBody,
  }) async {
    final uri = _uri(path);
    final body = jsonBody != null ? jsonEncode(jsonBody) : null;
    final headers = {
      ..._headers,
      if (body != null) 'Content-Type': 'application/json',
    };
    final req = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) req.body = body;
    final streamed = _client != null
        ? await _client!.send(req).timeout(requestTimeout)
        : await http.Client().send(req).timeout(requestTimeout);
    return http.Response.fromStream(streamed);
  }

  /// Đổi title/body của PR đang mở (nhánh đã có PR từ trước).
  Future<String> updatePullRequest({
    required RepoConfig repo,
    required String prUrl,
    required String title,
    required String body,
  }) async {
    final number = int.tryParse(prUrl.split('/').last);
    if (number == null) return prUrl;
    final res = await _send(
      'PATCH',
      '/repos/${repo.fullName}/pulls/$number',
      jsonBody: {'title': title, 'body': body},
    );
    decodeOrThrow(res, service: 'GitHub');
    return prUrl;
  }

  /// PR còn draft (vd mở bằng /blazeup:pr-ready) thì GitHub từ chối merge →
  /// chuyển sang "Ready for review" trước. REST không làm được, phải GraphQL.
  Future<void> markReadyIfDraft({
    required RepoConfig repo,
    required int number,
  }) async {
    final pr = await _get('/repos/${repo.fullName}/pulls/$number');
    if (pr is! Map || pr['draft'] != true) return;
    final nodeId = str(pr['node_id']);
    if (nodeId == null) {
      throw ApiException(
        'PR #$number đang là draft nhưng không đọc được node_id',
      );
    }
    final res = await _send(
      'POST',
      '/graphql',
      jsonBody: {
        'query':
            'mutation(\$id: ID!) { markPullRequestReadyForReview(input: {pullRequestId: \$id}) { pullRequest { isDraft } } }',
        'variables': {'id': nodeId},
      },
    );
    final j = decodeOrThrow(res, service: 'GitHub');
    final errors = j is Map ? j['errors'] : null;
    if (errors is List && errors.isNotEmpty) {
      final first = errors.first;
      final msg = first is Map ? str(first['message']) : null;
      throw ApiException(
        'Không bỏ được draft của PR #$number${msg == null ? '' : ': $msg'}',
      );
    }
  }

  /// Merge PR (merge commit) với commit title/message tự đặt; PR draft được
  /// chuyển sang Ready for review trước.
  Future<void> mergePullRequest({
    required RepoConfig repo,
    required int number,
    required String title,
    required String message,
  }) async {
    await markReadyIfDraft(repo: repo, number: number);
    final res = await _send(
      'PUT',
      '/repos/${repo.fullName}/pulls/$number/merge',
      jsonBody: {
        'merge_method': 'merge',
        'commit_title': title,
        'commit_message': message,
      },
    );
    if (res.statusCode == 405) {
      String? reason;
      try {
        final j = jsonDecode(res.body);
        if (j is Map) reason = str(j['message']);
      } catch (_) {}
      final r = (reason ?? '').toLowerCase();
      throw ApiException(
        r.contains('draft')
            ? 'PR vẫn đang ở dạng draft, chưa merge được. Bấm "Ready for review" trên GitHub rồi thử lại.'
            : r.contains('approv') || r.contains('review')
            ? 'Đang chờ member approve PR. Member approve xong thì bấm Tải lại rồi Merge.'
            : 'PR chưa merge được (đang có conflict hoặc check chưa xong)'
                  '${reason == null ? '' : ': $reason'}',
      );
    }
    decodeOrThrow(res, service: 'GitHub merge');
  }

  /// PR đã merge của `login` từ [since] (GitHub Search API, tối đa 500).
  Future<List<MergedPR>> mergedPRsSince(String login, DateTime since) async {
    final dateStr =
        '${since.year}-${since.month.toString().padLeft(2, '0')}-${since.day.toString().padLeft(2, '0')}';
    final q = 'is:pr is:merged author:$login merged:>=$dateStr';
    final out = <MergedPR>[];
    for (var page = 1; page <= 5; page++) {
      final j = await _get('/search/issues', {
        'q': q,
        'per_page': '100',
        'page': '$page',
        'sort': 'updated',
        'order': 'desc',
      });
      if (j is! Map) break;
      final items = j['items'];
      if (items is! List || (items as List).isEmpty) break;
      for (final item in items.whereType<Map>()) {
        final pr = item['pull_request'];
        final mergedAtStr = pr is Map ? str(pr['merged_at']) : null;
        final repoUrl = str(item['repository_url']) ?? '';
        out.add(
          MergedPR(
            title: str(item['title']) ?? '',
            url: str(item['html_url']) ?? '',
            number: item['number'] is num ? (item['number'] as num).toInt() : 0,
            repoName: repoUrl.split('/').last,
            mergedAt: mergedAtStr != null
                ? DateTime.tryParse(mergedAtStr)?.toLocal()
                : null,
            body: str(item['body']),
          ),
        );
      }
      final total = j['total_count'];
      if (out.length >= (total is num ? total.toInt() : 0)) break;
    }
    out.sort(
      (a, b) =>
          (b.mergedAt ?? DateTime(0)).compareTo(a.mergedAt ?? DateTime(0)),
    );
    return out;
  }

  /// Mọi PR đang mở vào nhánh gốc của [repos], kèm ai đang approve.
  /// Một lượt GraphQL cho tất cả repo (REST phải gọi riêng reviews từng PR,
  /// rất nhanh hết hạn mức 5.000 lượt/giờ).
  Future<List<ReviewPr>> openPrs(List<RepoConfig> repos) async {
    if (repos.isEmpty) return [];
    String q(String v) => jsonEncode(v);
    // Mỗi repo hỏi 2 nhánh gốc: dev/dev_new và production (PR "1:1").
    final targets = [
      for (final r in repos) ...[(r, r.base), (r, kProductionBranch)],
    ];
    final parts = [
      for (var i = 0; i < targets.length; i++)
        'r$i: repository(owner: ${q(targets[i].$1.owner)}, name: ${q(targets[i].$1.name)}) {'
            ' pullRequests(states: OPEN, baseRefName: ${q(targets[i].$2)}, first: 50,'
            ' orderBy: {field: UPDATED_AT, direction: DESC}) { nodes {'
            ' number title url isDraft updatedAt headRefName reviewDecision author { login }'
            ' reviews(last: 100) { nodes { state author { login } } } } } }',
    ];
    final res = await _send(
      'POST',
      '/graphql',
      jsonBody: {'query': '{ ${parts.join(' ')} }'},
    );
    final j = decodeOrThrow(res, service: 'GitHub');
    final data = j is Map ? j['data'] : null;
    if (data is! Map) {
      final errors = j is Map ? j['errors'] : null;
      throw ApiException(
        'GitHub GraphQL lỗi: ${errors is List && errors.isNotEmpty ? errors.first : j}',
      );
    }
    final out = <ReviewPr>[];
    for (var i = 0; i < targets.length; i++) {
      final r = data['r$i'];
      final prs = r is Map ? r['pullRequests'] : null;
      final nodes = prs is Map ? prs['nodes'] : null;
      if (nodes is! List) continue; // repo không truy cập được → bỏ qua
      for (final p in nodes.whereType<Map>()) {
        // Review mới nhất (không tính comment) của mỗi người quyết định.
        final latest = <String, String>{};
        final rv = p['reviews'];
        final rvNodes = rv is Map ? rv['nodes'] : null;
        if (rvNodes is List) {
          for (final n in rvNodes.whereType<Map>()) {
            final a = n['author'];
            final login = a is Map ? str(a['login']) : null;
            final state = str(n['state']);
            if (login == null || state == null || state == 'COMMENTED') {
              continue;
            }
            latest[login.toLowerCase()] = state;
          }
        }
        final a = p['author'];
        out.add(
          ReviewPr(
            repo: targets[i].$1,
            baseBranch: targets[i].$2,
            number: (p['number'] as num).toInt(),
            title: str(p['title']) ?? '',
            url: str(p['url']) ?? '',
            author: a is Map ? str(a['login']) ?? '' : '',
            branch: str(p['headRefName']) ?? '',
            draft: p['isDraft'] == true,
            reviewDecision: str(p['reviewDecision']),
            updatedAt: DateTime.tryParse(str(p['updatedAt']) ?? '')?.toLocal(),
            approvers: {
              for (final e in latest.entries)
                if (e.value == 'APPROVED') e.key,
            },
          ),
        );
      }
    }
    return out..sort(
      (a, b) =>
          (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)),
    );
  }

  /// Giờ hạn mức REST được mở lại (gọi /rate_limit không bị tính lượt).
  Future<DateTime?> rateLimitReset() async {
    try {
      final j = await _get('/rate_limit');
      final res = j is Map ? j['resources'] : null;
      final core = res is Map ? res['core'] : null;
      final reset = core is Map ? core['reset'] : null;
      return reset is num
          ? DateTime.fromMillisecondsSinceEpoch(reset.toInt() * 1000)
          : null;
    } catch (_) {
      return null;
    }
  }

  /// Approve PR bằng tài khoản GitHub đang đăng nhập.
  Future<void> approvePullRequest(RepoConfig repo, int number) async {
    final res = await _send(
      'POST',
      '/repos/${repo.fullName}/pulls/$number/reviews',
      jsonBody: {'event': 'APPROVE'},
    );
    if (res.statusCode == 422) {
      String? reason;
      try {
        final j = jsonDecode(res.body);
        if (j is Map) {
          final errs = j['errors'];
          reason = errs is List && errs.isNotEmpty
              ? errs.first.toString()
              : str(j['message']);
        }
      } catch (_) {}
      throw ApiException(
        'GitHub không cho approve PR #$number: ${reason ?? res.body}',
      );
    }
    decodeOrThrow(res, service: 'GitHub approve');
  }

  /// "1:1": dev (dev_new) của [repo] so với production — số commit dev đi
  /// trước và PR dev → production đang mở (nếu có) kèm người đã approve.
  Future<SyncStatus> syncStatus(RepoConfig repo) async {
    final cmp = await _get(
      '/repos/${repo.fullName}/compare/$kProductionBranch...${repo.base}',
    );
    final ahead = cmp is Map && cmp['ahead_by'] is num
        ? (cmp['ahead_by'] as num).toInt()
        : 0;
    final files = cmp is Map && cmp['files'] is List
        ? (cmp['files'] as List).length
        : 0;
    final open = await _get('/repos/${repo.fullName}/pulls', {
      'state': 'open',
      'base': kProductionBranch,
      'head': '${repo.owner}:${repo.base}',
      'per_page': '5',
    });
    final pr = open is List && open.isNotEmpty && open.first is Map
        ? open.first as Map
        : null;
    if (pr == null) {
      return SyncStatus(repo: repo, aheadBy: ahead, changedFiles: files);
    }
    final number = (pr['number'] as num).toInt();
    final reviews = await _get(
      '/repos/${repo.fullName}/pulls/$number/reviews',
      {'per_page': '100'},
    );
    final latest = <String, String>{};
    if (reviews is List) {
      for (final r in reviews.whereType<Map>()) {
        final u = r['user'];
        final login = u is Map ? str(u['login']) : null;
        final state = str(r['state']);
        if (login == null || state == null || state == 'COMMENTED') continue;
        latest[login.toLowerCase()] = state;
      }
    }
    return SyncStatus(
      repo: repo,
      aheadBy: ahead,
      changedFiles: files,
      prNumber: number,
      prUrl: str(pr['html_url']),
      prDraft: pr['draft'] == true,
      approvers: {
        for (final e in latest.entries)
          if (e.value == 'APPROVED') e.key,
      },
      changesRequested: latest.values.contains('CHANGES_REQUESTED'),
    );
  }

  /// Mở PR "1:1" dev (dev_new) → production; trả số PR. Đã có PR mở thì
  /// dùng lại PR đó.
  Future<int> createSyncPr(RepoConfig repo, {required int aheadBy}) async {
    final res = await _send(
      'POST',
      '/repos/${repo.fullName}/pulls',
      jsonBody: {
        'title': '1:1 ${repo.base} → $kProductionBranch',
        'head': repo.base,
        'base': kProductionBranch,
        'body':
            'Đồng bộ 1:1: đưa toàn bộ code của `${repo.base}` lên `$kProductionBranch` '
            '($aheadBy commit). Tạo từ Task Merge, cần member review rồi merge.',
      },
    );
    if (res.statusCode == 422) {
      final st = await syncStatus(repo);
      if (st.prNumber != null) return st.prNumber!;
    }
    final j = decodeOrThrow(res, service: 'GitHub');
    final n = j is Map ? j['number'] : null;
    if (n is! num) throw ApiException('Đã tạo PR nhưng không đọc được số PR');
    return n.toInt();
  }

  /// `pubspec.yaml` của [repo] trên nhánh [ref]: nội dung và sha của file.
  Future<({String text, String sha})> _pubspec(
    RepoConfig repo,
    String ref,
  ) async {
    final j = await _get('/repos/${repo.fullName}/contents/pubspec.yaml', {
      'ref': ref,
    });
    final b64 = j is Map ? str(j['content']) : null;
    final sha = j is Map ? str(j['sha']) : null;
    if (b64 == null || sha == null) {
      throw ApiException('Không đọc được pubspec.yaml của ${repo.name}');
    }
    final text = utf8.decode(base64.decode(b64.replaceAll(RegExp(r'\s'), '')));
    return (text: text, sha: sha);
  }

  /// Dòng `version:` trong pubspec.yaml của nhánh gốc (dev).
  Future<String?> pubspecVersion(RepoConfig repo) async =>
      readPubspecVersion((await _pubspec(repo, repo.base)).text);

  /// Đổi version: nhánh `chore/<handle>/bump-version-…` từ dev, một commit
  /// sửa dòng `version:`, rồi PR vào dev. Trả về link PR.
  Future<String> bumpVersion(
    RepoConfig repo, {
    required String version,
    required String handle,
  }) async {
    final file = await _pubspec(repo, repo.base);
    final updated = replacePubspecVersion(file.text, version);
    final title = 'chore: bump version to $version';
    final branch = versionBranch(handle, version);

    final ref = await _get(
      '/repos/${repo.fullName}/git/ref/heads/${repo.base}',
    );
    final baseSha = ref is Map && ref['object'] is Map
        ? str((ref['object'] as Map)['sha'])
        : null;
    if (baseSha == null) {
      throw ApiException('Không đọc được nhánh ${repo.base}');
    }
    final created = await _send(
      'POST',
      '/repos/${repo.fullName}/git/refs',
      jsonBody: {'ref': 'refs/heads/$branch', 'sha': baseSha},
    );
    if (created.statusCode == 422) {
      throw ApiException(
        'Nhánh $branch đã có. Xoá nhánh đó hoặc nhập version khác.',
      );
    }
    decodeOrThrow(created, service: 'GitHub');

    final put = await _send(
      'PUT',
      '/repos/${repo.fullName}/contents/pubspec.yaml',
      jsonBody: {
        'message': title,
        'content': base64.encode(utf8.encode(updated)),
        'sha': file.sha,
        'branch': branch,
      },
    );
    decodeOrThrow(put, service: 'GitHub');

    return createPullRequest(
      repo: repo,
      branch: branch,
      title: title,
      body:
          'Đổi `version:` trong pubspec.yaml thành `$version`. '
          'Tạo từ Task Merge; merge vào ${repo.base} xong thì 1:1 lên $kProductionBranch.',
    );
  }

  /// PR đổi version còn mở của [handle] (mới nhất), hoặc null.
  Future<VersionPr?> openVersionPr(RepoConfig repo, String handle) async {
    final j = await _get('/repos/${repo.fullName}/pulls', {
      'state': 'open',
      'base': repo.base,
      'per_page': '100',
    });
    if (j is! List) return null;
    final prefix = 'chore/$handle/bump-version-';
    for (final pr in j) {
      if (pr is! Map) continue;
      final head = pr['head'] is Map ? str((pr['head'] as Map)['ref']) : null;
      final title = str(pr['title']) ?? '';
      final url = str(pr['html_url']);
      final n = pr['number'];
      if (head == null ||
          !head.startsWith(prefix) ||
          url == null ||
          n is! num) {
        continue;
      }
      const t = 'chore: bump version to ';
      final v = title.startsWith(t) ? title.substring(t.length).trim() : head;
      return VersionPr(version: v, url: url, number: n.toInt(), branch: head);
    }
    return null;
  }

  /// Bỏ PR đổi version: đóng PR và xoá nhánh của nó.
  Future<void> dropVersionPr(RepoConfig repo, VersionPr pr) async {
    final closed = await _send(
      'PATCH',
      '/repos/${repo.fullName}/pulls/${pr.number}',
      jsonBody: {'state': 'closed'},
    );
    decodeOrThrow(closed, service: 'GitHub');
    final del = await _send(
      'DELETE',
      '/repos/${repo.fullName}/git/refs/heads/${pr.branch}',
    );
    // Nhánh đã bị xoá từ trước (404/422) thì coi như xong.
    if (del.statusCode != 204 &&
        del.statusCode != 404 &&
        del.statusCode != 422) {
      decodeOrThrow(del, service: 'GitHub');
    }
  }

  /// Tạo PR, trả về URL để mở trên trình duyệt.
  Future<String> createPullRequest({
    required RepoConfig repo,
    required String branch,
    required String title,
    required String body,
  }) async {
    final res = await _send(
      'POST',
      '/repos/${repo.fullName}/pulls',
      jsonBody: {
        'title': title,
        'head': branch,
        'base': repo.base,
        'body': body,
      },
    );
    if (res.statusCode == 422) {
      // PR đã tồn tại → dùng lại PR đang mở.
      final open = await _pulls(repo, branch, 'open');
      final url = open.isEmpty ? null : str(open.first['html_url']);
      if (url != null) return url;
    }
    final j = decodeOrThrow(res, service: 'GitHub');
    final url = j is Map ? str(j['html_url']) : null;
    if (url == null) throw ApiException('Đã tạo PR nhưng không đọc được link');
    return url;
  }
}

/// PR đổi version đang mở vào nhánh gốc.
class VersionPr {
  const VersionPr({
    required this.version,
    required this.url,
    required this.number,
    required this.branch,
  });
  final String version;
  final String url;
  final int number;
  final String branch;
}

/// Repo app chính có dòng version trên trang 1:1.
const kVersionRepos = {
  'blazeup-mobile-app',
  'blazeup-mobile-expense',
  'blazeup-mobile-messaging',
  'blazeup-mobile-support',
};

final _versionLine = RegExp(r'^version:[ \t]*(\S+)[ \t]*$', multiLine: true);

/// Giá trị dòng `version:` đầu tiên của pubspec.yaml.
String? readPubspecVersion(String yaml) =>
    _versionLine.firstMatch(yaml)?.group(1);

/// [yaml] với dòng `version:` đổi thành [version]; các dòng khác giữ nguyên.
String replacePubspecVersion(String yaml, String version) {
  if (_versionLine.firstMatch(yaml) == null) {
    throw ApiException('pubspec.yaml không có dòng version:');
  }
  return yaml.replaceFirst(_versionLine, 'version: $version');
}

/// Nhánh đổi version, vd `chore/hung.vu/bump-version-26.12.21-79`.
String versionBranch(String handle, String version) =>
    'chore/$handle/bump-version-${version.replaceAll(RegExp(r'[^0-9A-Za-z.]+'), '-')}';
