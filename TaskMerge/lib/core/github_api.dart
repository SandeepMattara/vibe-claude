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
  CommitInfo(this.sha, this.message, this.date);
  final String sha;
  final String message;
  final DateTime? date;

  String get subject => message.split('\n').first.trim();
  String get shortSha => sha.length > 7 ? sha.substring(0, 7) : sha;
}

class PendingBranch {
  PendingBranch({
    required this.repo,
    required this.branch,
    required this.commits,
    this.openPrUrl,
    this.openPrTitle,
    this.files = const [],
  });

  final RepoConfig repo;
  final String branch;

  /// Cũ → mới.
  final List<CommitInfo> commits;
  final String? openPrUrl;
  final String? openPrTitle;

  /// File code thay đổi so với nhánh gốc: `đường dẫn (+thêm/-xoá)`.
  final List<String> files;

  String get key => '${repo.fullName}#$branch';

  DateTime? get lastDate => commits.isEmpty ? null : commits.last.date;

  /// Title mặc định của task: message commit đầu tiên trên nhánh.
  String get defaultTitle => commits.isEmpty ? branch : commits.first.subject;

  /// Mô tả mặc định: chỉ nội dung code (commit + file thay đổi).
  String get defaultDescription {
    final b = StringBuffer();
    if (commits.length > 1) {
      for (final c in commits) {
        b.writeln('- ${c.subject}');
      }
    } else if (commits.isNotEmpty) {
      final rest = commits.first.message.split('\n').skip(1).join('\n').trim();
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
  GithubApi(this.token);
  final String token;

  Map<String, String> get _headers => {
    'Accept': 'application/vnd.github+json',
    'Authorization': 'Bearer $token',
    'X-GitHub-Api-Version': '2022-11-28',
  };

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.https('api.github.com', path, q);

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    final res = await http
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
      'per_page': '10',
    });
    return j is List ? j.whereType<Map>().toList() : const [];
  }

  /// Nhánh của mình (`<loại>/<handle>/<mô-tả>`) còn commit chưa vào nhánh gốc
  /// và chưa có PR đã merge.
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
    final mine = (await _branches(repo)).where(pattern.hasMatch).toList();
    final out = <PendingBranch>[];
    await Future.wait(
      mine.map((branch) async {
        final cmp = await _get(
          '/repos/${repo.fullName}/compare/${repo.base}...$branch',
        );
        if (cmp is! Map) return;
        final ahead = cmp['ahead_by'];
        if (ahead is! num || ahead <= 0) return;
        // Bỏ qua nhánh sync production→dev (tên chứa "local-merges", "sync-prod", v.v.)
        final branchLower = branch.toLowerCase();
        if (branchLower.contains('local-merges') ||
            branchLower.contains('sync-prod') ||
            branchLower.contains('production-local') ||
            branchLower.contains('merge-production')) return;
        // Bỏ qua nhánh mà toàn bộ commit đều là merge commit
        final rawCommits = cmp['commits'];
        if (rawCommits is List && rawCommits.isNotEmpty) {
          final msgs = rawCommits.whereType<Map>().map((c) =>
              str(c['commit'] is Map ? c['commit']['message'] : null) ?? '').toList();
          if (msgs.isNotEmpty && msgs.every((m) => m.startsWith('Merge '))) return;
        }
        final open = await _pulls(repo, branch, 'open');
        final commits = <CommitInfo>[];
        final raw = cmp['commits'];
        if (raw is List) {
          for (final c in raw.whereType<Map>()) {
            final commit = c['commit'];
            if (commit is! Map) continue;
            final author = commit['author'];
            commits.add(
              CommitInfo(
                str(c['sha']) ?? '',
                str(commit['message']) ?? '',
                DateTime.tryParse(
                  str(author is Map ? author['date'] : null) ?? '',
                )?.toLocal(),
              ),
            );
          }
        }
        out.add(
          PendingBranch(
            repo: repo,
            branch: branch,
            commits: commits,
            openPrUrl: open.isEmpty ? null : str(open.first['html_url']),
            openPrTitle: open.isEmpty ? null : str(open.first['title']),
            files: [
              if (cmp['files'] is List)
                for (final f in (cmp['files'] as List).whereType<Map>())
                  if (str(f['filename']) != null)
                    '${str(f['filename'])} (+${f['additions'] ?? 0}/-${f['deletions'] ?? 0})',
            ],
          ),
        );
      }),
    );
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
    final res = await http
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
    final res = await http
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
      if (items is! List || (items as List).isEmpty) break;
      for (final item in items.whereType<Map>()) {
        final pr = item['pull_request'];
        final mergedAtStr = pr is Map ? str(pr['merged_at']) : null;
        final repoUrl = str(item['repository_url']) ?? '';
        out.add(MergedPR(
          title: str(item['title']) ?? '',
          url: str(item['html_url']) ?? '',
          number: item['number'] is num
              ? (item['number'] as num).toInt()
              : 0,
          repoName: repoUrl.split('/').last,
          mergedAt: mergedAtStr != null
              ? DateTime.tryParse(mergedAtStr)?.toLocal()
              : null,
          body: str(item['body']),
        ));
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
    final res = await http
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
