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

class CommitInfo {
  CommitInfo(this.sha, this.message, this.date, {this.committedAt});
  final String sha;
  final String message;

  /// Thời điểm tác giả commit.
  final DateTime? date;

  /// Thời điểm commit vào cây hiện tại (rebase/amend sẽ mới hơn `date`).
  final DateTime? committedAt;

  /// Mốc thời gian mới nhất của commit — dùng để so với lần merge trước.
  DateTime? get newestDate {
    final a = date;
    final c = committedAt;
    if (a == null) return c;
    if (c == null) return a;
    return c.isAfter(a) ? c : a;
  }

  String get subject => message.split('\n').first.trim();
  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
}

class PendingBranch {
  PendingBranch({
    required this.repo,
    required this.branch,
    required this.commits,
    int? totalCommits,
    this.mergedPrAt,
    this.mergedHeadShas = const {},
    this.mergedPrNumbers = const {},
    this.closedPrNumbers = const {},
    this.openPrUrl,
    this.openPrTitle,
    this.files = const [],
  }) : totalCommits = totalCommits ?? commits.length;

  final RepoConfig repo;
  final String branch;

  /// Cũ → mới.
  final List<CommitInfo> commits;

  /// Số commit GitHub báo là nhánh đi trước nhánh gốc (`total_commits`).
  /// Lớn hơn `commits.length` nghĩa là đọc còn thiếu.
  final int totalCommits;

  /// Lần merge PR gần nhất của nhánh này (nếu nhánh từng được merge).
  final DateTime? mergedPrAt;

  /// Head sha của những PR đã merge của nhánh — mốc để biết commit nào đã
  /// vào nhánh gốc rồi, chính xác hơn so theo ngày.
  final Set<String> mergedHeadShas;

  /// Số hiệu những PR của nhánh này đã merge (để biết PR app lưu xong chưa).
  final Set<int> mergedPrNumbers;

  /// PR của nhánh bị đóng mà không merge — PR đó coi như bỏ, phải làm PR mới.
  final Set<int> closedPrNumbers;
  final String? openPrUrl;
  final String? openPrTitle;

  /// File code thay đổi so với nhánh gốc: `đường dẫn (+thêm/-xoá)`.
  final List<String> files;

  String get key => '${repo.fullName}#$branch';

  DateTime? get lastDate => commits.isEmpty ? null : commits.last.date;

  /// Commit chưa nằm trong PR nào đã merge (phần việc chưa có task/PR).
  ///
  /// Compare trả commit theo thứ tự cũ → mới, nên mọi commit đứng sau head
  /// của PR đã merge gần nhất là việc mới. Nhánh merge kiểu merge-commit thì
  /// commit cũ không còn trong danh sách, lúc đó cả danh sách đều là việc mới.
  List<CommitInfo> get commitsAfterMerge {
    if (mergedHeadShas.isEmpty) return commits;
    var cut = -1;
    for (var i = 0; i < commits.length; i++) {
      if (mergedHeadShas.contains(commits[i].sha)) cut = i;
    }
    return cut < 0 ? commits : commits.sublist(cut + 1);
  }

  /// Title mặc định của task: message commit đầu tiên trên nhánh.
  String get defaultTitle => commits.isEmpty
      ? branch
      : (commitsAfterMerge.firstOrNull ?? commits.first).subject;

  /// Mô tả mặc định: chỉ nội dung code (commit + file thay đổi).
  String get defaultDescription {
    final b = StringBuffer();
    final list = commitsAfterMerge.isEmpty ? commits : commitsAfterMerge;
    if (list.length > 1) {
      for (final c in list) {
        b.writeln('- ${c.subject}');
      }
    } else if (list.isNotEmpty) {
      final rest = list.first.message.split('\n').skip(1).join('\n').trim();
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
  GithubApi(this.token, {http.Client? client})
    : _client = client ?? http.Client();
  final String token;

  /// Tiêm được client để test không cần mạng.
  final http.Client _client;

  Map<String, String> get _headers => {
    'Accept': 'application/vnd.github+json',
    'Authorization': 'Bearer $token',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.https('api.github.com', path, q);

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    final res = await _client
        .get(_uri(path, q), headers: _headers)
        .timeout(requestTimeout);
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
      'per_page': '100',
    });
    return j is List ? j.whereType<Map>().toList() : const [];
  }

  /// Chỉ các loại nhánh harness cho phép (feature/… cũ không tính).
  static RegExp branchPattern(String handle) => RegExp(
    '^(feat|fix|refactor|chore|docs|perf|test|hotfix|build|ci)/'
    '${RegExp.escape(handle)}/',
    caseSensitive: false,
  );

  /// Mọi commit của `base...branch`, lấy đủ mọi trang (GitHub trả tối đa
  /// 250 commit mỗi trang, nhánh dài hơn phải sang trang tiếp).
  Future<(List<CommitInfo>, int, List<String>)> _compare(
    RepoConfig repo,
    String branch,
  ) async {
    final path = '/repos/${repo.fullName}/compare/${repo.base}...$branch';
    final first = await _get(path, {'per_page': '250', 'page': '1'});
    if (first is! Map) return (const <CommitInfo>[], 0, const <String>[]);
    final ahead = first['ahead_by'];
    if (ahead is! num || ahead <= 0) {
      return (const <CommitInfo>[], 0, const <String>[]);
    }
    final totalRaw = first['total_commits'];
    final total = totalRaw is num ? totalRaw.toInt() : ahead.toInt();
    final commits = commitsFromJson(first['commits']);
    // Nhánh > 250 commit: đọc tiếp các trang còn lại, giữ thứ tự cũ → mới.
    for (var page = 2; commits.length < total && page <= 40; page++) {
      final more = await _get(path, {'per_page': '250', 'page': '$page'});
      if (more is! Map) break;
      final next = commitsFromJson(more['commits']);
      if (next.isEmpty) break;
      final seen = commits.map((c) => c.sha).toSet();
      final fresh = next.where((c) => !seen.contains(c.sha)).toList();
      if (fresh.isEmpty) break;
      commits.addAll(fresh);
    }
    final files = <String>[
      if (first['files'] is List)
        for (final f in (first['files'] as List).whereType<Map>())
          if (str(f['filename']) != null)
            '${str(f['filename'])} (+${f['additions'] ?? 0}/-${f['deletions'] ?? 0})',
    ];
    return (commits, total, files);
  }

  /// Đọc mảng `commits` của compare API thành [CommitInfo].
  static List<CommitInfo> commitsFromJson(dynamic raw) {
    final out = <CommitInfo>[];
    if (raw is! List) return out;
    for (final c in raw.whereType<Map>()) {
      final commit = c['commit'];
      if (commit is! Map) continue;
      final author = commit['author'];
      final committer = commit['committer'];
      DateTime? at(Object? node) => node is Map
          ? DateTime.tryParse(str(node['date']) ?? '')?.toLocal()
          : null;
      out.add(
        CommitInfo(
          str(c['sha']) ?? '',
          str(commit['message']) ?? '',
          at(author),
          committedAt: at(committer),
        ),
      );
    }
    return out;
  }

  /// Trạng thái hiện tại của 1 nhánh, `null` khi nhánh không còn gì chờ merge.
  Future<PendingBranch?> pendingBranch(RepoConfig repo, String branch) async {
    final (commits, total, files) = await _compare(repo, branch);
    if (commits.isEmpty && total <= 0) return null;
    final closed = await _pulls(repo, branch, 'closed');
    final merged = closed.where((p) => p['merged_at'] != null).toList();
    int? numberOf(Map p) =>
        p['number'] is num ? (p['number'] as num).toInt() : null;
    final closedNumbers = closed
        .where((p) => p['merged_at'] == null)
        .map(numberOf)
        .whereType<int>()
        .toSet();
    // So bằng sha chứ không bằng ngày: commit viết trước lúc merge nhưng push
    // sau vẫn phải tính là việc mới.
    final mergedHeads = merged
        .map((p) => p['head'] is Map ? str((p['head'] as Map)['sha']) : null)
        .whereType<String>()
        .toSet();
    final mergedNumbers = merged.map(numberOf).whereType<int>().toSet();
    final mergedAt = merged
        .map((p) => DateTime.tryParse(str(p['merged_at']) ?? '')?.toLocal())
        .whereType<DateTime>()
        .fold<DateTime?>(
          null,
          (acc, d) => acc == null || d.isAfter(acc) ? d : acc,
        );
    // Tip của nhánh đã nằm trong một PR đã merge (kể cả squash: nhánh vẫn
    // "ahead" nhưng không có gì mới) → xong.
    if (isFullyMerged(commits: commits, mergedHeadShas: mergedHeads)) {
      return null;
    }
    final open = await _pulls(repo, branch, 'open');
    return PendingBranch(
      repo: repo,
      branch: branch,
      commits: commits,
      totalCommits: total,
      mergedPrAt: mergedAt,
      mergedHeadShas: mergedHeads,
      mergedPrNumbers: mergedNumbers,
      closedPrNumbers: closedNumbers,
      openPrUrl: open.isEmpty ? null : str(open.first['html_url']),
      openPrTitle: open.isEmpty ? null : str(open.first['title']),
      files: files,
    );
  }

  /// Nhánh coi như đã merge xong khi commit mới nhất của nó chính là head của
  /// một PR đã merge. Tách riêng để test được không cần mạng.
  static bool isFullyMerged({
    required List<CommitInfo> commits,
    required Set<String> mergedHeadShas,
  }) {
    if (commits.isEmpty) return true;
    return mergedHeadShas.contains(commits.last.sha);
  }

  /// Nhánh của mình (`<loại>/<handle>/<mô-tả>`) còn commit chưa vào nhánh gốc
  /// và chưa có PR đã merge.
  Future<List<PendingBranch>> pendingBranches(
    RepoConfig repo,
    String handle,
  ) async {
    final pattern = branchPattern(handle);
    final mine = (await _branches(repo)).where(pattern.hasMatch).toList();
    final found = await Future.wait(mine.map((b) => pendingBranch(repo, b)));
    final out = found.whereType<PendingBranch>().toList();
    out.sort(
      (a, b) =>
          (b.lastDate ?? DateTime(0)).compareTo(a.lastDate ?? DateTime(0)),
    );
    return out;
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
    final res = await _client
        .patch(
          _uri('/repos/${repo.fullName}/pulls/$number'),
          headers: _headers,
          body: jsonEncode({'title': title, 'body': body}),
        )
        .timeout(requestTimeout);
    decodeOrThrow(res, service: 'GitHub');
    return prUrl;
  }

  /// Merge PR (merge commit) với commit title/message tự đặt.
  Future<void> mergePullRequest({
    required RepoConfig repo,
    required int number,
    required String title,
    required String message,
  }) async {
    final res = await _client
        .put(
          _uri('/repos/${repo.fullName}/pulls/$number/merge'),
          headers: _headers,
          body: jsonEncode({
            'merge_method': 'merge',
            'commit_title': title,
            'commit_message': message,
          }),
        )
        .timeout(requestTimeout);
    if (res.statusCode == 405) {
      throw ApiException(
        'PR chưa merge được (đang có conflict, chưa đủ review hoặc check chưa xong)',
      );
    }
    decodeOrThrow(res, service: 'GitHub merge');
  }

  /// PR đã merge của `login` trong 7 ngày gần nhất (GitHub Search API).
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
      if (items is! List || items.isEmpty) break;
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

  /// Tạo PR, trả về URL để mở trên trình duyệt.
  Future<String> createPullRequest({
    required RepoConfig repo,
    required String branch,
    required String title,
    required String body,
  }) async {
    final res = await _client
        .post(
          _uri('/repos/${repo.fullName}/pulls'),
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'head': branch,
            'base': repo.base,
            'body': body,
          }),
        )
        .timeout(requestTimeout);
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
