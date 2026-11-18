import 'package:flutter_test/flutter_test.dart';
import 'package:task_merge/core/github_api.dart';

void main() {
  test('RepoConfig.parse', () {
    final a = RepoConfig.parse('blazeup-mobile-app:dev')!;
    expect(a.fullName, 'blazeupai/blazeup-mobile-app');
    expect(a.base, 'dev');
    final b = RepoConfig.parse('me/repo:dev_new')!;
    expect(b.fullName, 'me/repo');
    expect(b.base, 'dev_new');
    expect(RepoConfig.parse('blazeup-mobile-expense')!.base, 'dev');
    expect(RepoConfig.parse('# comment'), isNull);
    expect(RepoConfig.parse('   '), isNull);
  });

  test('PendingBranch default title/description', () {
    final b = PendingBranch(
      repo: RepoConfig.parse('blazeup-mobile-app:dev')!,
      branch: 'fix/hung.vu/splash',
      commits: [
        CommitInfo(
          'abcdef123',
          'Fix splash context\n\nUse mounted check',
          null,
        ),
      ],
    );
    expect(b.defaultTitle, 'Fix splash context');
    expect(b.defaultDescription, contains('Use mounted check'));
    expect(b.defaultDescription, isNot(contains('Branch')));
    final withFiles = PendingBranch(
      repo: b.repo,
      branch: b.branch,
      commits: b.commits,
      files: ['lib/a.dart (+4/-0)'],
    );
    expect(withFiles.defaultDescription, contains('- lib/a.dart (+4/-0)'));
  });
}
