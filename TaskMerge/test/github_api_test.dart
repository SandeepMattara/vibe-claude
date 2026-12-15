import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/github_api.dart';
import 'package:task_merge/core/http_util.dart';

/// Giả lập GitHub API: không ra mạng, chỉ trả JSON theo đường dẫn.
GithubApi apiWith(
  Map<String, dynamic> Function(http.Request req) handler, {
  List<String>? log,
}) {
  final client = MockClient((req) async {
    log?.add('${req.method} ${req.url.path}?${req.url.query}');
    final r = handler(req);
    return http.Response(
      jsonEncode(r['body']),
      (r['status'] ?? 200) as int,
      headers: {'content-type': 'application/json'},
    );
  });
  return GithubApi('token', client: client);
}

Map<String, dynamic> commitJson(String sha, String msg, String date) => {
  'sha': sha,
  'commit': {
    'message': msg,
    'author': {'date': date},
    'committer': {'date': date},
  },
};

Map<String, dynamic> prJson(
  int number, {
  String? mergedAt,
  String state = 'closed',
  String headSha = 'x',
}) => {
  'number': number,
  'state': state,
  'merged_at': mergedAt,
  'html_url': 'https://github.com/me/repo/pull/$number',
  'title': 'BU-$number',
  'head': {'sha': headSha, 'ref': 'feat/hung.vu/a'},
};

void main() {
  final repo = RepoConfig.parse('me/repo:dev')!;
  const branch = 'feat/hung.vu/a';

  group('pendingBranch đọc đúng số commit', () {
    test('nhánh 5 commit, chưa từng merge → trả đủ 5', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': {
              'ahead_by': 5,
              'total_commits': 5,
              'commits': [
                for (var i = 1; i <= 5; i++)
                  commitJson('c$i', 'Việc $i', '2026-11-2${i}T02:00:00Z'),
              ],
              'files': [
                {'filename': 'lib/a.dart', 'additions': 4, 'deletions': 1},
              ],
            },
          };
        }
        return {'body': <dynamic>[]};
      });
      final b = await api.pendingBranch(repo, branch);
      expect(b, isNotNull);
      expect(b!.commits.length, 5);
      expect(b.totalCommits, 5);
      expect(b.commitsAfterMerge.length, 5);
      expect(b.files, ['lib/a.dart (+4/-1)']);
      expect(b.openPrUrl, isNull);
    });

    test('nhánh hơn 250 commit → đọc tiếp trang 2, không bị cắt', () async {
      final log = <String>[];
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          final page = int.parse(req.url.queryParameters['page'] ?? '1');
          final start = (page - 1) * 250 + 1;
          final end = page == 1 ? 250 : 260;
          return {
            'body': {
              'ahead_by': 260,
              'total_commits': 260,
              'commits': [
                for (var i = start; i <= end; i++)
                  commitJson('c$i', 'Việc $i', '2026-11-24T02:00:00Z'),
              ],
            },
          };
        }
        return {'body': <dynamic>[]};
      }, log: log);
      final b = await api.pendingBranch(repo, branch);
      expect(b!.commits.length, 260);
      expect(b.totalCommits, 260);
      expect(b.commits.first.sha, 'c1');
      expect(b.commits.last.sha, 'c260');
      expect(
        log.where((l) => l.contains('/compare/')).length,
        2,
        reason: 'gọi đúng 2 trang',
      );
    });

    test('trang sau trả lại commit cũ → dừng, không lặp vô hạn', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': {
              'ahead_by': 300,
              'total_commits': 300,
              'commits': [
                for (var i = 1; i <= 2; i++)
                  commitJson('c$i', 'Việc $i', '2026-11-24T02:00:00Z'),
              ],
            },
          };
        }
        return {'body': <dynamic>[]};
      });
      final b = await api.pendingBranch(repo, branch);
      expect(b!.commits.length, 2);
      expect(
        b.totalCommits,
        300,
        reason: 'giữ số GitHub báo để UI cảnh báo đọc thiếu',
      );
    });
  });

  group('pendingBranch với nhánh đã từng merge', () {
    Map<String, dynamic> compareBody(List<String> shas, {int? total}) => {
      'ahead_by': shas.length,
      'total_commits': total ?? shas.length,
      'commits': [
        for (final s in shas) commitJson(s, 'Việc $s', '2026-11-24T02:00:00Z'),
      ],
    };

    test(
      'merge commit: 2 commit cũ đã vào dev, 3 commit mới → vẫn hiện',
      () async {
        final api = apiWith((req) {
          if (req.url.path.contains('/compare/')) {
            return {
              'body': compareBody(['c3', 'c4', 'c5']),
            };
          }
          if (req.url.queryParameters['state'] == 'closed') {
            return {
              'body': [
                prJson(1, mergedAt: '2026-11-23T10:00:00Z', headSha: 'c2'),
              ],
            };
          }
          return {'body': <dynamic>[]};
        });
        final b = await api.pendingBranch(repo, branch);
        expect(b, isNotNull);
        expect(b!.totalCommits, 3);
        expect(b.commitsAfterMerge.map((c) => c.sha), ['c3', 'c4', 'c5']);
        expect(b.mergedPrNumbers, {1});
        expect(b.mergedPrAt, isNotNull);
      },
    );

    test('squash merge, chưa làm gì thêm → biến mất khỏi danh sách', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': compareBody(['c1', 'c2']),
          };
        }
        if (req.url.queryParameters['state'] == 'closed') {
          return {
            'body': [
              prJson(1, mergedAt: '2026-11-23T10:00:00Z', headSha: 'c2'),
            ],
          };
        }
        return {'body': <dynamic>[]};
      });
      expect(await api.pendingBranch(repo, branch), isNull);
    });

    test('squash merge rồi làm thêm → chỉ lấy commit mới làm task', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': compareBody(['c1', 'c2', 'c3', 'c4']),
          };
        }
        if (req.url.queryParameters['state'] == 'closed') {
          return {
            'body': [
              prJson(1, mergedAt: '2026-11-23T10:00:00Z', headSha: 'c2'),
            ],
          };
        }
        return {'body': <dynamic>[]};
      });
      final b = await api.pendingBranch(repo, branch);
      expect(b!.commitsAfterMerge.map((c) => c.sha), ['c3', 'c4']);
      expect(b.defaultDescription, isNot(contains('Việc c1')));
    });

    test('nhánh không còn gì đi trước dev → null', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': {'ahead_by': 0, 'total_commits': 0, 'commits': <dynamic>[]},
          };
        }
        return {'body': <dynamic>[]};
      });
      expect(await api.pendingBranch(repo, branch), isNull);
    });

    test(
      'PR đang mở được đính kèm, PR đóng không merge được ghi nhận',
      () async {
        final api = apiWith((req) {
          if (req.url.path.contains('/compare/')) {
            return {
              'body': compareBody(['c1']),
            };
          }
          if (req.url.queryParameters['state'] == 'closed') {
            return {
              'body': [prJson(7, state: 'closed')],
            };
          }
          return {
            'body': [prJson(8, state: 'open')],
          };
        });
        final b = await api.pendingBranch(repo, branch);
        expect(b!.closedPrNumbers, {7});
        expect(b.mergedPrNumbers, isEmpty);
        expect(b.openPrUrl, 'https://github.com/me/repo/pull/8');
        expect(b.openPrTitle, 'BU-8');
        // Title là mã task app đặt → không phải PR tự tạo.
        expect(b.hasOwnPr, isFalse);
        expect(b.openPrDraft, isFalse);
      },
    );

    test('PR draft tự tạo (pr-ready): giữ title, biết là draft', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': compareBody(['c1']),
          };
        }
        if (req.url.queryParameters['state'] == 'closed') {
          return {'body': []};
        }
        return {
          'body': [
            {
              ...prJson(9, state: 'open'),
              'title': 'fix(chat): sửa lỗi gửi tin',
              'body': '## Checks\n| check | PASS |',
              'draft': true,
              'node_id': 'PR_node9',
            },
          ],
        };
      });
      final b = (await api.pendingBranch(repo, branch))!;
      expect(b.hasOwnPr, isTrue);
      expect(b.openPrDraft, isTrue);
      expect(b.openPrNodeId, 'PR_node9');
      expect(b.openPrBody, contains('Checks'));
      expect(b.defaultTitle, 'fix(chat): sửa lỗi gửi tin');
    });
  });

  group('pendingBranches lọc theo handle', () {
    test('chỉ quét nhánh đúng mẫu của mình', () async {
      final compared = <String>[];
      final api = apiWith((req) {
        if (req.url.path.endsWith('/branches')) {
          return {
            'body': [
              {'name': 'dev'},
              {'name': 'feat/hung.vu/a'},
              {'name': 'feature/hung.vu/cu'},
              {'name': 'fix/nam.tran/b'},
            ],
          };
        }
        if (req.url.path.contains('/compare/')) {
          compared.add(req.url.path.split('...').last);
          return {
            'body': {
              'ahead_by': 1,
              'total_commits': 1,
              'commits': [commitJson('c1', 'Việc 1', '2026-11-24T02:00:00Z')],
            },
          };
        }
        return {'body': <dynamic>[]};
      });
      final list = await api.pendingBranches(repo, 'hung.vu');
      expect(list.map((b) => b.branch), ['feat/hung.vu/a']);
      expect(compared, ['feat/hung.vu/a']);
    });

    test('nhận đủ 10 loại nhánh, bỏ feature/ và handle gần giống', () async {
      final types = [
        'feat',
        'fix',
        'refactor',
        'chore',
        'docs',
        'perf',
        'test',
        'hotfix',
        'build',
        'ci',
      ];
      final api = apiWith((req) {
        if (req.url.path.endsWith('/branches')) {
          return {
            'body': [
              for (final t in types) {'name': '$t/hung.vu/x'},
              {'name': 'FEAT/Hung.Vu/hoa-thuong'},
              {'name': 'feature/hung.vu/cu'},
              // Dấu chấm trong handle phải escape, không khớp ký tự bất kỳ.
              {'name': 'feat/hungxvu/x'},
              {'name': 'feat/hung.vu'},
              {'name': 'dev'},
            ],
          };
        }
        if (req.url.path.contains('/compare/')) {
          return {
            'body': {
              'ahead_by': 1,
              'total_commits': 1,
              'commits': [commitJson('c1', 'Việc 1', '2026-11-24T02:00:00Z')],
            },
          };
        }
        return {'body': <dynamic>[]};
      });
      final list = await api.pendingBranches(repo, 'hung.vu');
      final names = list.map((b) => b.branch).toSet();
      for (final t in types) {
        expect(names, contains('$t/hung.vu/x'), reason: t);
      }
      expect(names, contains('FEAT/Hung.Vu/hoa-thuong'));
      expect(names, isNot(contains('feature/hung.vu/cu')));
      expect(names, isNot(contains('feat/hungxvu/x')));
      expect(names, isNot(contains('feat/hung.vu')));
      expect(names, isNot(contains('dev')));
    });
  });

  group('đọc commit từ JSON của compare API', () {
    test('lấy sha, message, đổi ngày UTC sang giờ máy', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': {
              'ahead_by': 1,
              'total_commits': 1,
              'commits': [
                commitJson(
                  'abc1234567',
                  'Fix login\n\nchi tiết',
                  '2026-11-24T02:00:00Z',
                ),
              ],
            },
          };
        }
        return {'body': <dynamic>[]};
      });
      final b = await api.pendingBranch(repo, branch);
      final c = b!.commits.single;
      expect(c.sha, 'abc1234567');
      expect(c.shortSha, 'abc1234');
      expect(c.subject, 'Fix login');
      expect(c.date!.isUtc, isFalse, reason: 'đổi sang giờ máy');
      expect(b.defaultDescription, contains('chi tiết'));
    });

    test('bỏ phần tử hỏng, chịu được thiếu trường ngày', () async {
      final api = apiWith((req) {
        if (req.url.path.contains('/compare/')) {
          return {
            'body': {
              'ahead_by': 2,
              'total_commits': 2,
              'commits': [
                {'sha': 'x1'},
                {
                  'sha': 'x2',
                  'commit': {'message': 'Chỉ có message'},
                },
              ],
            },
          };
        }
        return {'body': <dynamic>[]};
      });
      final b = await api.pendingBranch(repo, branch);
      expect(b!.commits.map((c) => c.sha), ['x2']);
      expect(b.commits.single.date, isNull);
      expect(b.lastDate, isNull);
    });
  });

  group('tạo và merge PR', () {
    test('PR đã tồn tại (422) → dùng lại PR đang mở', () async {
      final api = apiWith((req) {
        if (req.method == 'POST') {
          return {
            'status': 422,
            'body': {'message': 'A pull request already exists'},
          };
        }
        return {
          'body': [prJson(8, state: 'open')],
        };
      });
      final url = await api.createPullRequest(
        repo: repo,
        branch: branch,
        title: 'BU-1',
        body: 'mô tả',
      );
      expect(url, 'https://github.com/me/repo/pull/8');
    });

    test('tạo PR thành công trả link PR mới', () async {
      final api = apiWith((req) {
        expect(req.method, 'POST');
        final sent = jsonDecode(req.body) as Map;
        expect(sent['head'], branch);
        expect(sent['base'], 'dev');
        expect(sent['title'], 'BU-2');
        return {
          'status': 201,
          'body': {'html_url': 'https://github.com/me/repo/pull/9'},
        };
      });
      expect(
        await api.createPullRequest(
          repo: repo,
          branch: branch,
          title: 'BU-2',
          body: 'mô tả',
        ),
        'https://github.com/me/repo/pull/9',
      );
    });

    test('merge gửi đúng merge_method và commit message', () async {
      String? sentBody;
      final api = apiWith((req) {
        sentBody = req.body;
        return {
          'body': {'merged': true},
        };
      });
      await api.mergePullRequest(
        repo: repo,
        number: 9,
        title: 'BU-2 Việc 3',
        message: 'BU-2 Merge pull request #9 from me/$branch',
      );
      final sent = jsonDecode(sentBody!) as Map;
      expect(sent['merge_method'], 'merge');
      expect(sent['commit_title'], 'BU-2 Việc 3');
      expect(sent['commit_message'], contains('Merge pull request #9'));
    });

    test('merge bị chặn (405) → báo lỗi dễ hiểu', () async {
      final api = apiWith(
        (req) => req.method == 'GET'
            ? {
                'body': {'number': 9, 'draft': false},
              }
            : {
                'status': 405,
                'body': {'message': 'Pull Request is not mergeable'},
              },
      );
      expect(
        () => api.mergePullRequest(
          repo: repo,
          number: 9,
          title: 't',
          message: 'm',
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('chưa merge được'),
          ),
        ),
      );
    });

    test('token hỏng (401) → báo tạo token mới', () async {
      final api = apiWith(
        (req) => {
          'status': 401,
          'body': {'message': 'Bad credentials'},
        },
      );
      expect(
        api.login(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('hết hạn'),
          ),
        ),
      );
    });
  });

  group('mergePullRequest với PR draft', () {
    Map<String, dynamic> handler(
      http.Request req, {
      required bool draft,
      int mergeStatus = 200,
      Map<String, dynamic>? graphqlBody,
    }) {
      if (req.method == 'GET' && req.url.path == '/repos/me/repo/pulls/9') {
        return {
          'body': {'number': 9, 'draft': draft, 'node_id': 'PR_node9'},
        };
      }
      if (req.method == 'POST' && req.url.path == '/graphql') {
        return {
          'body':
              graphqlBody ??
              {
                'data': {
                  'markPullRequestReadyForReview': {
                    'pullRequest': {'isDraft': false},
                  },
                },
              },
        };
      }
      if (req.method == 'PUT' &&
          req.url.path == '/repos/me/repo/pulls/9/merge') {
        return {
          'status': mergeStatus,
          'body': mergeStatus == 200
              ? {'merged': true}
              : {'message': 'Pull Request is still a draft'},
        };
      }
      return {'status': 404, 'body': {}};
    }

    test('PR draft → bỏ draft (GraphQL, đúng node_id) rồi mới merge', () async {
      final log = <String>[];
      String? sentNodeId;
      final api = apiWith((req) {
        if (req.url.path == '/graphql') {
          sentNodeId =
              (jsonDecode(req.body) as Map)['variables']['id'] as String?;
        }
        return handler(req, draft: true);
      }, log: log);
      await api.mergePullRequest(
        repo: repo,
        number: 9,
        title: 'BLAZ11-1 x',
        message: 'm',
      );
      expect(log.map((l) => l.split('?').first).toList(), [
        'GET /repos/me/repo/pulls/9',
        'POST /graphql',
        'PUT /repos/me/repo/pulls/9/merge',
      ]);
      expect(sentNodeId, 'PR_node9');
    });

    test('PR không draft → không gọi GraphQL', () async {
      final log = <String>[];
      final api = apiWith((req) => handler(req, draft: false), log: log);
      await api.mergePullRequest(
        repo: repo,
        number: 9,
        title: 't',
        message: 'm',
      );
      expect(log.any((l) => l.contains('/graphql')), isFalse);
      expect(log.last, startsWith('PUT /repos/me/repo/pulls/9/merge'));
    });

    test('GraphQL trả lỗi → báo lỗi, không merge', () async {
      final log = <String>[];
      final api = apiWith(
        (req) => handler(
          req,
          draft: true,
          graphqlBody: {
            'errors': [
              {'message': 'Resource not accessible by integration'},
            ],
          },
        ),
        log: log,
      );
      await expectLater(
        api.mergePullRequest(repo: repo, number: 9, title: 't', message: 'm'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('Không bỏ được draft'),
          ),
        ),
      );
      expect(log.any((l) => l.startsWith('PUT')), isFalse);
    });

    test('405 vì draft → thông báo nói rõ là draft', () async {
      final api = apiWith(
        (req) => handler(req, draft: false, mergeStatus: 405),
      );
      await expectLater(
        api.mergePullRequest(repo: repo, number: 9, title: 't', message: 'm'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('draft'),
          ),
        ),
      );
    });
  });

  test('isTaskNumber', () {
    expect(PendingBranch.isTaskNumber('BLAZ11-166'), isTrue);
    expect(PendingBranch.isTaskNumber('BU-8'), isTrue);
    expect(PendingBranch.isTaskNumber('fix(chat): BLAZ11-1'), isFalse);
  });

  test('openPrs: 1 lượt GraphQL, draft, approve mới nhất của từng người', () async {
    final repo = RepoConfig.parse('me/repo:dev')!;
    Map<String, dynamic> review(String who, String state) => {
      'author': {'login': who},
      'state': state,
    };
    final log = <String>[];
    final api = apiWith((req) {
      expect(req.url.path, '/graphql');
      expect(jsonDecode(req.body)['query'], contains('baseRefName: "dev"'));
      return {
        'body': {
          'data': {
            'r0': {
              'pullRequests': {
                'nodes': [
                  {
                    'number': 1,
                    'title': 'feat: a',
                    'url': 'https://github.com/me/repo/pull/1',
                    'isDraft': false,
                    'headRefName': 'feat/hung/a',
                    'reviewDecision': 'APPROVED',
                    'author': {'login': 'hung'},
                    'reviews': {
                      'nodes': [
                        review('Lead', 'APPROVED'),
                        review('bob', 'APPROVED'),
                        review('bob', 'CHANGES_REQUESTED'), // bob đổi ý
                        review('carol', 'COMMENTED'),
                      ],
                    },
                  },
                  {
                    'number': 2,
                    'title': 'wip',
                    'url': 'https://github.com/me/repo/pull/2',
                    'isDraft': true,
                    'headRefName': 'feat/dane/b',
                    'author': {'login': 'dane'},
                    'reviews': {'nodes': []},
                  },
                ],
              },
            },
          },
        },
      };
    }, log: log);
    final prs = await api.openPrs([repo]);
    expect(log, hasLength(1));
    final p1 = prs.firstWhere((p) => p.number == 1);
    final p2 = prs.firstWhere((p) => p.number == 2);
    expect(p1.isBy('Hung'), isTrue);
    expect(p1.approvers, {'lead'});
    expect(p1.approvedBy('LEAD'), isTrue);
    expect(p1.approvedBy('bob'), isFalse);
    expect(p2.draft, isTrue);
    expect(p2.branch, 'feat/dane/b');
    expect(p1.reviewDecision, 'APPROVED');
    expect(p2.reviewDecision, isNull);
  });
}
