import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/github_api.dart';

/// "1:1": dev (dev_new) → production through a PR per repo.

http.Response _json(Object o, [int code = 200]) => http.Response(
  jsonEncode(o),
  code,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  final repo = RepoConfig('blazeupai', 'blazeup-mobile-app', 'dev');
  final common = RepoConfig(
    'blazeupai',
    'blazeup-mobile-common-widgets',
    'dev_new',
  );

  test('dev ahead, no PR → needs a PR', () async {
    final seen = <String>[];
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        seen.add('${r.method} ${r.url.path}?${r.url.query}');
        if (r.url.path.contains('/compare/')) {
          return _json({
            'ahead_by': 24,
            'files': [{}, {}],
          });
        }
        return _json([]);
      }),
    );
    final st = await gh.syncStatus(repo);
    expect(
      [st.aheadBy, st.changedFiles, st.hasPr, st.inSync],
      [24, 2, false, false],
    );
    expect(seen.first, contains('/compare/production...dev'));
    expect(seen.last, contains('base=production'));
    expect(seen.last, contains('head=blazeupai%3Adev'));
  });

  test('common-widgets compares dev_new', () async {
    String? path;
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        path ??= r.url.path;
        return r.url.path.contains('/compare/')
            ? _json({'ahead_by': 0, 'files': []})
            : _json([]);
      }),
    );
    final st = await gh.syncStatus(common);
    expect(path, contains('/compare/production...dev_new'));
    expect(st.inSync, isTrue);
  });

  test('only merge commits ahead, same files → already 1:1', () async {
    final gh = GithubApi(
      't',
      client: MockClient(
        (r) async => r.url.path.contains('/compare/')
            ? _json({'ahead_by': 3, 'files': []})
            : _json([]),
      ),
    );
    expect((await gh.syncStatus(repo)).inSync, isTrue);
  });

  test('open PR: waiting, approved, changes requested', () async {
    Future<SyncStatus> run(List<Map> reviews) => GithubApi(
      't',
      client: MockClient((r) async {
        if (r.url.path.contains('/compare/')) {
          return _json({
            'ahead_by': 5,
            'files': [{}],
          });
        }
        if (r.url.path.endsWith('/reviews')) return _json(reviews);
        return _json([
          {
            'number': 470,
            'html_url': 'https://github.com/x/pull/470',
            'draft': false,
          },
        ]);
      }),
    ).syncStatus(repo);
    final waiting = await run([]);
    expect(
      [waiting.hasPr, waiting.approved, waiting.prNumber],
      [true, false, 470],
    );
    final ok = await run([
      {
        'user': {'login': 'Kain'},
        'state': 'COMMENTED',
      },
      {
        'user': {'login': 'Kain'},
        'state': 'APPROVED',
      },
    ]);
    expect(
      [ok.approved, ok.approvers],
      [
        true,
        {'kain'},
      ],
    );
    final no = await run([
      {
        'user': {'login': 'Dane'},
        'state': 'APPROVED',
      },
      {
        'user': {'login': 'Kain'},
        'state': 'CHANGES_REQUESTED',
      },
    ]);
    expect(no.approved, isFalse);
    expect(no.changesRequested, isTrue);
  });

  test('create PR: head dev, base production, not draft', () async {
    Map? body;
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        if (r.method == 'POST') {
          body = jsonDecode(r.body) as Map;
          return _json({'number': 471}, 201);
        }
        return _json([]);
      }),
    );
    final n = await gh.createSyncPr(common, aheadBy: 7);
    expect(n, 471);
    expect(
      [body!['head'], body!['base'], body!['title']],
      ['dev_new', 'production', '1:1 dev_new → production'],
    );
    expect(body!.containsKey('draft'), isFalse);
  });

  test('create PR when one is open already (422) → reuse it', () async {
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        if (r.method == 'POST') return _json({'message': 'exists'}, 422);
        if (r.url.path.contains('/compare/'))
          return _json({
            'ahead_by': 2,
            'files': [{}],
          });
        if (r.url.path.endsWith('/reviews')) return _json([]);
        return _json([
          {'number': 469, 'html_url': 'u', 'draft': false},
        ]);
      }),
    );
    expect(await gh.createSyncPr(repo, aheadBy: 2), 469);
  });
}
