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

  test('PendingBranch gom đủ mọi commit của nhánh', () {
    final b = PendingBranch(
      repo: RepoConfig.parse('blazeup-mobile-app:dev')!,
      branch: 'feat/hung.vu/task',
      commits: [
        for (var i = 1; i <= 5; i++)
          CommitInfo('sha$i', 'Commit $i', DateTime(2026, 11, 20, i)),
      ],
      totalCommits: 5,
    );
    expect(b.commits.length, 5);
    expect(b.totalCommits, 5);
    final lines = b.defaultDescription.split('\n');
    for (var i = 1; i <= 5; i++) {
      expect(lines, contains('- Commit $i'));
    }
    expect(b.defaultTitle, 'Commit 1');
    expect(b.lastDate, DateTime(2026, 11, 20, 5));
  });

  test('totalCommits mặc định bằng số commit đọc được', () {
    final b = PendingBranch(
      repo: RepoConfig.parse('me/repo:dev')!,
      branch: 'fix/hung.vu/x',
      commits: [CommitInfo('a', 'One', null)],
    );
    expect(b.totalCommits, 1);
  });

  test('nhánh đã merge: chỉ lấy commit mới hơn lần merge', () {
    final merged = DateTime(2026, 11, 20, 12);
    final b = PendingBranch(
      repo: RepoConfig.parse('me/repo:dev')!,
      branch: 'feat/hung.vu/again',
      commits: [
        CommitInfo('old1', 'Cũ 1', DateTime(2026, 11, 20, 9)),
        CommitInfo('old2', 'Cũ 2', DateTime(2026, 11, 20, 10)),
        CommitInfo('new1', 'Mới 1', DateTime(2026, 11, 20, 14)),
        CommitInfo('new2', 'Mới 2', DateTime(2026, 11, 20, 15)),
      ],
      mergedPrAt: merged,
    );
    expect(b.commitsAfterMerge.map((c) => c.sha), ['new1', 'new2']);
    expect(b.defaultTitle, 'Mới 1');
    expect(b.defaultDescription, contains('- Mới 2'));
    expect(b.defaultDescription, isNot(contains('- Cũ 1')));
  });

  test('commit rebase sau khi merge vẫn được tính là mới', () {
    final merged = DateTime(2026, 11, 20, 12);
    final c = CommitInfo(
      'r1',
      'Rebase',
      DateTime(2026, 11, 19),
      committedAt: DateTime(2026, 11, 20, 13),
    );
    expect(c.newestDate, DateTime(2026, 11, 20, 13));
    final b = PendingBranch(
      repo: RepoConfig.parse('me/repo:dev')!,
      branch: 'feat/hung.vu/rebased',
      commits: [c],
      mergedPrAt: merged,
    );
    expect(b.commitsAfterMerge.length, 1);
  });
}
