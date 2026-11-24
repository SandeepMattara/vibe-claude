import 'package:flutter_test/flutter_test.dart';
import 'package:task_merge/core/app_state.dart';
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

  PendingBranch branchWith({
    required List<CommitInfo> commits,
    Set<String> mergedHeads = const {},
    DateTime? mergedAt,
  }) => PendingBranch(
    repo: RepoConfig.parse('me/repo:dev')!,
    branch: 'feat/hung.vu/again',
    commits: commits,
    mergedPrAt: mergedAt,
    mergedHeadShas: mergedHeads,
  );

  CommitInfo c(String sha, String msg, [DateTime? at]) =>
      CommitInfo(sha, msg, at, committedAt: at);

  group('nhánh đã merge rồi làm tiếp', () {
    // Nhánh 2 commit, đã merge cả 2 lên dev (merge commit) → compare chỉ còn
    // 2 commit mới. Phải hiện lại trong danh sách.
    test('merge commit: 2 commit cũ đã vào dev, 2 commit mới vẫn hiện', () {
      final commits = [c('c3', 'Việc 3'), c('c4', 'Việc 4')];
      expect(
        GithubApi.isFullyMerged(commits: commits, mergedHeadShas: {'c2'}),
        isFalse,
      );
      final b = branchWith(commits: commits, mergedHeads: {'c2'});
      expect(b.commitsAfterMerge.map((x) => x.sha), ['c3', 'c4']);
      expect(b.defaultTitle, 'Việc 3');
      expect(b.defaultDescription, contains('- Việc 4'));
    });

    // Squash merge: nhánh vẫn "ahead" cả 4 commit, nhưng c1..c2 đã vào dev.
    test('squash merge: chỉ 2 commit sau head đã merge là việc mới', () {
      final commits = [
        c('c1', 'Việc 1'),
        c('c2', 'Việc 2'),
        c('c3', 'Việc 3'),
        c('c4', 'Việc 4'),
      ];
      expect(
        GithubApi.isFullyMerged(commits: commits, mergedHeadShas: {'c2'}),
        isFalse,
      );
      final b = branchWith(commits: commits, mergedHeads: {'c2'});
      expect(b.commitsAfterMerge.map((x) => x.sha), ['c3', 'c4']);
      expect(b.defaultDescription, isNot(contains('- Việc 1')));
    });

    test('merge xong, chưa làm gì thêm → không hiện nữa', () {
      final commits = [c('c1', 'Việc 1'), c('c2', 'Việc 2')];
      expect(
        GithubApi.isFullyMerged(commits: commits, mergedHeadShas: {'c2'}),
        isTrue,
      );
      expect(
        GithubApi.isFullyMerged(commits: const [], mergedHeadShas: const {}),
        isTrue,
      );
    });

    test('commit viết trước lúc merge nhưng push sau vẫn là việc mới', () {
      final mergedAt = DateTime(2026, 11, 24, 15);
      final commits = [
        c('c3', 'Việc 3', DateTime(2026, 11, 24, 9)),
        c('c4', 'Việc 4', DateTime(2026, 11, 24, 10)),
      ];
      expect(
        GithubApi.isFullyMerged(commits: commits, mergedHeadShas: {'c2'}),
        isFalse,
      );
      final b = branchWith(
        commits: commits,
        mergedHeads: {'c2'},
        mergedAt: mergedAt,
      );
      expect(b.commitsAfterMerge.length, 2);
    });

    test('nhiều PR đã merge: cắt theo head merge gần nhất', () {
      final commits = [
        c('c1', 'Việc 1'),
        c('c2', 'Việc 2'),
        c('c3', 'Việc 3'),
        c('c4', 'Việc 4'),
        c('c5', 'Việc 5'),
      ];
      final b = branchWith(commits: commits, mergedHeads: {'c2', 'c4'});
      expect(b.commitsAfterMerge.map((x) => x.sha), ['c5']);
      expect(
        GithubApi.isFullyMerged(commits: commits, mergedHeadShas: {'c2', 'c4'}),
        isFalse,
      );
    });
  });

  group('vòng mới sau khi PR đã merge', () {
    PendingBranch after({
      Set<String> mergedUrls = const {},
      DateTime? mergedAt,
      String? openPr,
    }) => PendingBranch(
      repo: RepoConfig.parse('me/repo:dev')!,
      branch: 'feat/hung.vu/again',
      commits: [CommitInfo('c3', 'Việc 3', null)],
      mergedPrAt: mergedAt,
      mergedPrUrls: mergedUrls,
      openPrUrl: openPr,
    );

    test('app tự merge xong rồi push thêm → vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        prUrl: 'https://github.com/me/repo/pull/1',
        merged: true,
      );
      expect(
        AppState.isNewRound(after(mergedAt: DateTime(2026, 11, 24)), r),
        isTrue,
      );
    });

    test('merge tay trên GitHub (record chưa đánh dấu) → vẫn là vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        prUrl: 'https://github.com/me/repo/pull/1',
      );
      final b = after(
        mergedUrls: {'https://github.com/me/repo/pull/1'},
        mergedAt: DateTime(2026, 11, 24),
      );
      expect(AppState.isNewRound(b, r), isTrue);
    });

    test('PR vừa tạo xong, chưa merge → không phải vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-2',
        prUrl: 'https://github.com/me/repo/pull/2',
      );
      final b = after(
        mergedUrls: {'https://github.com/me/repo/pull/1'},
        mergedAt: DateTime(2026, 11, 24),
        openPr: 'https://github.com/me/repo/pull/2',
      );
      expect(AppState.isNewRound(b, r), isFalse);
    });
  });
}
