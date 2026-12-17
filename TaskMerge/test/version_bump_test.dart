import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_merge/core/github_api.dart';

/// 1:1 page: the version line of the main apps, changed through a PR to dev.

http.Response _json(Object o, [int code = 200]) => http.Response(
  jsonEncode(o),
  code,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _yaml =
    'name: blazeup_mobile_app\ndescription: x\n\nversion: 26.12.21+78\n'
    'environment:\n  sdk: ">=3.0.0"\n  # version: 1.0.0\n';

void main() {
  final repo = RepoConfig('blazeupai', 'blazeup-mobile-app', 'dev');

  test('reads and replaces only the version line', () {
    expect(readPubspecVersion(_yaml), '26.12.21+78');
    final out = replacePubspecVersion(_yaml, '26.12.21+79');
    expect(readPubspecVersion(out), '26.12.21+79');
    expect(out, _yaml.replaceFirst('26.12.21+78', '26.12.21+79'));
    expect(
      () => replacePubspecVersion('name: x\n', '1.0.0'),
      throwsA(isA<Exception>()),
    );
  });

  test('branch name', () {
    expect(
      versionBranch('hung.vu', '26.12.21+79'),
      'chore/hung.vu/bump-version-26.12.21-79',
    );
  });

  test('bump: branch from dev, one commit, PR to dev', () async {
    final calls = <String>[];
    Map? put, pr, ref;
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        calls.add('${r.method} ${r.url.path}');
        if (r.url.path.endsWith('/contents/pubspec.yaml') &&
            r.method == 'GET') {
          expect(r.url.queryParameters['ref'], 'dev');
          return _json({
            'content': base64.encode(utf8.encode(_yaml)),
            'sha': 'f1',
          });
        }
        if (r.url.path.endsWith('/git/ref/heads/dev')) {
          return _json({
            'object': {'sha': 'd1'},
          });
        }
        if (r.url.path.endsWith('/git/refs')) {
          ref = jsonDecode(r.body);
          return _json({}, 201);
        }
        if (r.method == 'PUT') {
          put = jsonDecode(r.body);
          return _json({}, 200);
        }
        if (r.url.path.endsWith('/pulls') && r.method == 'POST') {
          pr = jsonDecode(r.body);
          return _json({'html_url': 'https://github.com/x/pull/9'}, 201);
        }
        return _json({}, 404);
      }),
    );
    final url = await gh.bumpVersion(
      repo,
      version: '26.12.21+79',
      handle: 'hung.vu',
    );
    expect(url, 'https://github.com/x/pull/9');
    expect(ref, {
      'ref': 'refs/heads/chore/hung.vu/bump-version-26.12.21-79',
      'sha': 'd1',
    });
    expect(put!['branch'], 'chore/hung.vu/bump-version-26.12.21-79');
    expect(put!['sha'], 'f1');
    expect(put!['message'], 'chore: bump version to 26.12.21+79');
    expect(
      readPubspecVersion(utf8.decode(base64.decode(put!['content']))),
      '26.12.21+79',
    );
    expect(
      [pr!['title'], pr!['head'], pr!['base']],
      [
        'chore: bump version to 26.12.21+79',
        'chore/hung.vu/bump-version-26.12.21-79',
        'dev',
      ],
    );
    expect(
      calls.where((c) => c.startsWith('PUT') || c.startsWith('POST')),
      hasLength(3),
    );
  });

  test('branch already there → clear error, nothing written', () async {
    var writes = 0;
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        if (r.method == 'GET' && r.url.path.endsWith('pubspec.yaml')) {
          return _json({
            'content': base64.encode(utf8.encode(_yaml)),
            'sha': 'f1',
          });
        }
        if (r.method == 'GET') {
          return _json({
            'object': {'sha': 'd1'},
          });
        }
        if (r.url.path.endsWith('/git/refs')) {
          return _json({'message': 'Reference already exists'}, 422);
        }
        writes++;
        return _json({});
      }),
    );
    await expectLater(
      gh.bumpVersion(repo, version: '26.12.21+79', handle: 'hung.vu'),
      throwsA(predicate((e) => '$e'.contains('đã có'))),
    );
    expect(writes, 0);
  });

  test('finds my open version PR, ignores others', () async {
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        expect(r.url.queryParameters['state'], 'open');
        expect(r.url.queryParameters['base'], 'dev');
        return _json([
          {
            'number': 5,
            'title': 'chore: bump version to 1.0.0+1',
            'html_url': 'u5',
            'head': {'ref': 'chore/kain/bump-version-1.0.0-1'},
          },
          {
            'number': 7,
            'title': 'fix: something',
            'html_url': 'u7',
            'head': {'ref': 'fix/hung.vu/x'},
          },
          {
            'number': 9,
            'title': 'chore: bump version to 26.12.21+79',
            'html_url': 'u9',
            'head': {'ref': 'chore/hung.vu/bump-version-26.12.21-79'},
          },
        ]);
      }),
    );
    final pr = await gh.openVersionPr(repo, 'hung.vu');
    expect(pr?.number, 9);
    expect(pr?.version, '26.12.21+79');
    expect(pr?.url, 'u9');
    expect(pr?.branch, 'chore/hung.vu/bump-version-26.12.21-79');

    final none = GithubApi('t', client: MockClient((_) async => _json([])));
    expect(await none.openVersionPr(repo, 'hung.vu'), isNull);
  });

  test('drop closes the PR and deletes its branch', () async {
    final calls = <String>[];
    final gh = GithubApi(
      't',
      client: MockClient((r) async {
        calls.add('${r.method} ${r.url.path}');
        if (r.method == 'PATCH') {
          expect(jsonDecode(r.body), {'state': 'closed'});
          return _json({'state': 'closed'});
        }
        return http.Response('', 204);
      }),
    );
    await gh.dropVersionPr(
      repo,
      const VersionPr(
        version: '26.12.21+79',
        url: 'u',
        number: 9,
        branch: 'chore/hung.vu/bump-version-26.12.21-79',
      ),
    );
    expect(calls, [
      'PATCH /repos/blazeupai/blazeup-mobile-app/pulls/9',
      'DELETE /repos/blazeupai/blazeup-mobile-app/git/refs/heads/chore/hung.vu/bump-version-26.12.21-79',
    ]);
  });
}
