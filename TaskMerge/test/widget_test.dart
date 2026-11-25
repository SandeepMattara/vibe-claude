import 'package:flutter_test/flutter_test.dart';
import 'package:task_merge/core/app_state.dart';
import 'package:task_merge/core/blazeup_api.dart';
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
      Set<int> mergedPrs = const {},
      DateTime? mergedAt,
      String? openPr,
    }) => PendingBranch(
      repo: RepoConfig.parse('me/repo:dev')!,
      branch: 'feat/hung.vu/again',
      commits: [CommitInfo('c3', 'Việc 3', null)],
      mergedPrAt: mergedAt,
      mergedPrNumbers: mergedPrs,
      openPrUrl: openPr,
    );

    test('app tự merge xong rồi push thêm → vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        prUrl: 'https://github.com/me/repo/pull/1',
        merged: true,
      );
      // Trước khi tải lại, dữ liệu nhánh chưa biết PR#1 đã merge → giữ nguyên
      // trạng thái "đã merge", không nhảy về nút tạo task.
      expect(
        AppState.isNewRound(after(mergedAt: DateTime(2026, 11, 24)), r),
        isFalse,
      );
      // Sau khi tải lại: nhánh báo PR#1 đã merge → vòng mới.
      expect(
        AppState.isNewRound(
          after(mergedPrs: {1}, mergedAt: DateTime(2026, 11, 24)),
          r,
        ),
        isTrue,
      );
    });

    test('merge tay trên GitHub (record chưa đánh dấu) → vẫn là vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        prUrl: 'https://github.com/me/repo/pull/1',
      );
      final b = after(mergedPrs: {1}, mergedAt: DateTime(2026, 11, 24));
      expect(AppState.isNewRound(b, r), isTrue);
    });

    test('PR vừa tạo xong, chưa merge → không phải vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-2',
        prUrl: 'https://github.com/me/repo/pull/2',
      );
      final b = after(
        mergedPrs: {1},
        mergedAt: DateTime(2026, 11, 24),
        openPr: 'https://github.com/me/repo/pull/2',
      );
      expect(AppState.isNewRound(b, r), isFalse);
    });
  });

  // Ba case theo đúng kịch bản dùng thật trên nhánh A.
  group('nhánh A qua từng vòng', () {
    final repo = RepoConfig.parse('me/repo:dev')!;
    const branch = 'feat/hung.vu/a';

    CommitInfo cm(String sha, String msg) => CommitInfo(sha, msg, null);

    PendingBranch build({
      required List<CommitInfo> commits,
      Set<String> mergedHeads = const {},
      Set<int> mergedPrs = const {},
      String? openPr,
    }) => PendingBranch(
      repo: repo,
      branch: branch,
      commits: commits,
      totalCommits: commits.length,
      mergedPrAt: mergedPrs.isEmpty ? null : DateTime(2026, 11, 24, 15),
      mergedHeadShas: mergedHeads,
      mergedPrNumbers: mergedPrs,
      openPrUrl: openPr,
    );

    test('case 1: nhánh A có 2 commit → hiện với đúng 2 commit', () {
      final a = build(commits: [cm('c1', 'Việc 1'), cm('c2', 'Việc 2')]);
      expect(
        GithubApi.isFullyMerged(commits: a.commits, mergedHeadShas: const {}),
        isFalse,
      );
      expect(a.totalCommits, 2);
      expect(a.commitsAfterMerge.length, 2);
      expect(a.defaultDescription, contains('- Việc 1'));
      expect(a.defaultDescription, contains('- Việc 2'));
    });

    test('case 2: làm thêm 3 commit → hiện lại với đủ 5 commit', () {
      final a = build(
        commits: [for (var i = 1; i <= 5; i++) cm('c$i', 'Việc $i')],
      );
      expect(a.totalCommits, 5);
      expect(a.commitsAfterMerge.length, 5);
      final lines = a.defaultDescription.split('\n');
      for (var i = 1; i <= 5; i++) {
        expect(lines, contains('- Việc $i'));
      }
    });

    test('case 3: merge 2 commit xong, làm thêm 3 → hiện lại 3 commit, '
        'tạo task mới rồi merge tiếp được', () {
      // Vòng 1: 2 commit, tạo task + PR #1, merge vào dev.
      final round1 = build(commits: [cm('c1', 'Việc 1'), cm('c2', 'Việc 2')]);
      final rec = MergeRecord(
        taskNumber: 'BU-1',
        taskTitle: 'Việc 1',
        prUrl: 'https://github.com/me/repo/pull/1',
      );
      expect(
        AppState.isNewRound(round1, rec),
        isFalse,
        reason: 'PR#1 chưa merge',
      );
      rec.merged = true;

      // Ngay sau khi merge, dữ liệu nhánh còn cũ → vẫn là "đã merge", không
      // được nhảy về trạng thái tạo task.
      expect(AppState.isNewRound(round1, rec), isFalse);

      // Tải lại sau khi push thêm 3 commit: c1,c2 đã vào dev nên compare chỉ
      // còn c3,c4,c5; PR #1 đã merge với head = c2.
      final round2 = build(
        commits: [cm('c3', 'Việc 3'), cm('c4', 'Việc 4'), cm('c5', 'Việc 5')],
        mergedHeads: {'c2'},
        mergedPrs: {1},
      );
      expect(
        GithubApi.isFullyMerged(
          commits: round2.commits,
          mergedHeadShas: round2.mergedHeadShas,
        ),
        isFalse,
        reason: 'còn commit mới → không được biến mất',
      );
      expect(round2.totalCommits, 3);
      expect(round2.commitsAfterMerge.map((c) => c.sha), ['c3', 'c4', 'c5']);
      expect(round2.defaultTitle, 'Việc 3');
      expect(round2.defaultDescription, isNot(contains('- Việc 1')));

      // Record cũ (PR #1 đã merge) → vòng mới: hiện lại nút tạo task & PR.
      expect(AppState.isNewRound(round2, rec), isTrue);

      // Vòng 2: task mới + PR #2 → chưa merge nên không còn là vòng mới nữa,
      // nút chuyển sang "Merge trên GitHub".
      final rec2 = MergeRecord(
        taskNumber: 'BU-2',
        taskTitle: 'Việc 3',
        prUrl: 'https://github.com/me/repo/pull/2',
      );
      expect(AppState.isNewRound(round2, rec2), isFalse);
      rec2.merged = true;
      expect(
        AppState.isNewRound(round2, rec2),
        isFalse,
        reason: 'vừa merge PR#2, dữ liệu nhánh còn cũ',
      );

      // Tải lại sau vòng 2: tip nhánh (c5) chính là head của PR #2 đã merge
      // → nhánh hết việc, biến mất khỏi danh sách.
      expect(
        GithubApi.isFullyMerged(
          commits: [cm('c3', 'Việc 3'), cm('c4', 'Việc 4'), cm('c5', 'Việc 5')],
          mergedHeadShas: {'c2', 'c5'},
        ),
        isTrue,
      );
    });
  });

  group('PR bị đóng mà không merge', () {
    final repo = RepoConfig.parse('me/repo:dev')!;

    PendingBranch branchWithClosed({
      Set<int> merged = const {},
      Set<int> closed = const {},
      String? openPr,
    }) => PendingBranch(
      repo: repo,
      branch: 'feat/hung.vu/closed',
      commits: [CommitInfo('c1', 'Việc 1', null)],
      mergedPrNumbers: merged,
      closedPrNumbers: closed,
      openPrUrl: openPr,
    );

    test('PR đóng không merge → vòng mới, tạo task mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        prUrl: 'https://github.com/me/repo/pull/7',
      );
      expect(AppState.isNewRound(branchWithClosed(closed: {7}), r), isTrue);
    });

    test('PR vẫn mở → không phải vòng mới', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        prUrl: 'https://github.com/me/repo/pull/8',
      );
      final b = branchWithClosed(
        closed: {7},
        openPr: 'https://github.com/me/repo/pull/8',
      );
      expect(AppState.isNewRound(b, r), isFalse);
    });

    test('record chưa có PR → chưa tính vòng nào', () {
      expect(
        AppState.isNewRound(branchWithClosed(closed: {7}), MergeRecord()),
        isFalse,
      );
    });
  });

  group('lọc nhánh theo handle', () {
    test('nhận đúng các loại nhánh hợp lệ', () {
      final p = GithubApi.branchPattern('hung.vu');
      for (final type in [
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
      ]) {
        expect(p.hasMatch('$type/hung.vu/abc'), isTrue, reason: type);
      }
      expect(
        p.hasMatch('FEAT/Hung.Vu/abc'),
        isTrue,
        reason: 'không phân biệt hoa thường',
      );
    });

    test('bỏ nhánh không đúng mẫu hoặc của người khác', () {
      final p = GithubApi.branchPattern('hung.vu');
      expect(p.hasMatch('feature/hung.vu/abc'), isFalse);
      expect(p.hasMatch('feat/nam.tran/abc'), isFalse);
      expect(p.hasMatch('dev'), isFalse);
      expect(p.hasMatch('feat/hung.vu'), isFalse, reason: 'thiếu phần mô tả');
      // Dấu chấm trong handle phải được escape, không khớp ký tự bất kỳ.
      expect(p.hasMatch('feat/hungxvu/abc'), isFalse);
    });
  });

  group('đọc commit từ JSON của compare API', () {
    test('lấy sha, message, ngày author và committer', () {
      final list = GithubApi.commitsFromJson([
        {
          'sha': 'abc1234567',
          'commit': {
            'message': 'Fix login\n\nchi tiết',
            'author': {'date': '2026-11-24T02:00:00Z'},
            'committer': {'date': '2026-11-24T03:00:00Z'},
          },
        },
      ]);
      expect(list.length, 1);
      expect(list.first.sha, 'abc1234567');
      expect(list.first.shortSha, 'abc1234');
      expect(list.first.subject, 'Fix login');
      expect(list.first.date!.isUtc, isFalse, reason: 'đổi sang giờ máy');
      expect(list.first.newestDate, list.first.committedAt);
    });

    test('bỏ qua phần tử hỏng, chịu được thiếu trường', () {
      final list = GithubApi.commitsFromJson([
        {'sha': 'x1'},
        'rác',
        {
          'sha': 'x2',
          'commit': {'message': 'Chỉ có message'},
        },
      ]);
      expect(list.map((c) => c.sha), ['x2']);
      expect(list.first.date, isNull);
      expect(list.first.newestDate, isNull);
    });

    test('JSON không phải list thì trả danh sách rỗng', () {
      expect(GithubApi.commitsFromJson(null), isEmpty);
      expect(GithubApi.commitsFromJson({'commits': <dynamic>[]}), isEmpty);
    });
  });

  group('nhánh chưa có commit nào đọc được', () {
    test('defaultTitle lùi về tên nhánh', () {
      final b = PendingBranch(
        repo: RepoConfig.parse('me/repo:dev')!,
        branch: 'feat/hung.vu/empty',
        commits: const [],
      );
      expect(b.defaultTitle, 'feat/hung.vu/empty');
      expect(b.defaultDescription, isEmpty);
      expect(b.lastDate, isNull);
      expect(b.key, 'me/repo#feat/hung.vu/empty');
    });
  });

  group('commit message khi merge', () {
    test('title là mã task cộng title task, message theo mẫu merge', () {
      final s = AppState();
      final b = PendingBranch(
        repo: RepoConfig.parse('me/repo:dev')!,
        branch: 'feat/hung.vu/a',
        commits: [CommitInfo('c1', 'Việc 1', null)],
      );
      s.records[b.key] = MergeRecord(
        taskNumber: 'BU-123',
        taskTitle: 'Việc 1',
        prUrl: 'https://github.com/me/repo/pull/9',
      );
      expect(s.mergeTitleFor(b), 'BU-123 Việc 1');
      expect(
        s.mergeMessageFor(b),
        'BU-123 Merge pull request #9 from me/feat/hung.vu/a',
      );
    });

    test('chưa có record thì dùng title mặc định của nhánh', () {
      final s = AppState();
      final b = PendingBranch(
        repo: RepoConfig.parse('me/repo:dev')!,
        branch: 'feat/hung.vu/a',
        commits: [CommitInfo('c1', 'Việc 1', null)],
      );
      expect(s.mergeTitleFor(b), 'Việc 1');
    });
  });

  group('lưu và đọc lại record', () {
    test('toJson rồi fromJson giữ nguyên dữ liệu', () {
      final r = MergeRecord(
        taskNumber: 'BU-1',
        taskTitle: 'Việc 1',
        prUrl: 'https://github.com/me/repo/pull/3',
        merged: true,
        createdAt: DateTime(2026, 11, 24, 9, 30),
      );
      final back = MergeRecord.fromJson(r.toJson());
      expect(back.taskNumber, 'BU-1');
      expect(back.taskTitle, 'Việc 1');
      expect(back.prUrl, r.prUrl);
      expect(back.merged, isTrue);
      expect(back.createdAt, DateTime(2026, 11, 24, 9, 30));
      expect(back.prNumber, 3);
    });

    test('record rỗng: prNumber null, chưa merged', () {
      final back = MergeRecord.fromJson(MergeRecord().toJson());
      expect(back.prNumber, isNull);
      expect(back.merged, isFalse);
      expect(back.createdAt, isNull);
    });
  });

  group('mặc định tạo task', () {
    test('chọn High (không lấy Highest) và type Bug', () {
      final o = ProjectOptions(
        [Taxonomy('s1', 'Open', isDefault: true), Taxonomy('s2', 'Doing')],
        [
          Taxonomy('p0', 'Highest'),
          Taxonomy('p1', 'High'),
          Taxonomy('p2', 'Low', isDefault: true),
        ],
        ['Feature', 'Bug', 'Story'],
      );
      expect(o.defaultStatusId, 's1');
      expect(o.highPriorityId, 'p1');
      expect(o.bugType, 'Bug');
    });

    test(
      'không có High thì lấy priority mặc định, không có Bug lấy cái đầu',
      () {
        final o = ProjectOptions(
          [Taxonomy('s1', 'Open')],
          [Taxonomy('p1', 'Low'), Taxonomy('p2', 'Medium', isDefault: true)],
          ['Feature', 'Story'],
        );
        expect(
          o.defaultStatusId,
          's1',
          reason: 'không có isDefault thì lấy cái đầu',
        );
        expect(o.highPriorityId, 'p2');
        expect(o.bugType, 'Feature');
      },
    );
  });

  group('milestone của project', () {
    test('bỏ milestone đã đóng hoặc hoàn thành', () {
      final s = AppState();
      s.projects = [
        Taxonomy(
          'prj',
          'BlazeUp Mobile',
          milestones: [
            Taxonomy('m1', 'Sprint 1', status: 'COMPLETED'),
            Taxonomy('m2', 'Sprint 2', status: 'OPEN'),
            Taxonomy('m3', 'Sprint 3', status: 'CLOSED'),
            Taxonomy('m4', 'Sprint 4'),
          ],
        ),
      ];
      expect(s.milestonesOf('prj').map((m) => m.id), ['m2', 'm4']);
      expect(s.milestoneName('prj', 'm2'), 'Sprint 2');
      expect(s.milestoneName('prj', null), isNull);
      expect(s.milestonesOf('khac'), isEmpty);
    });
  });

  group('handle và token', () {
    test('handle lấy phần trước @ của email BlazeUp khi chưa đặt', () {
      final s = AppState();
      s.blazeup.email = 'hung.vu@terralogic.com';
      expect(s.effectiveHandle, 'hung.vu');
      s.branchHandle = '  nam.tran  ';
      expect(s.effectiveHandle, 'nam.tran');
    });

    test('ưu tiên token dán tay, không có thì dùng token gh CLI', () {
      final s = AppState();
      expect(s.hasGithub, isFalse);
      s.ghCliToken = 'gho_cli';
      expect(s.effectiveGithubToken, 'gho_cli');
      expect(s.usingGhCli, isTrue);
      s.githubToken = 'ghp_tay';
      expect(s.effectiveGithubToken, 'ghp_tay');
      expect(s.usingGhCli, isFalse);
      expect(s.hasGithub, isTrue);
    });
  });

  group('cấu hình repo nhiều dòng', () {
    test('bỏ dòng trống và dòng ghi chú', () {
      final s = AppState();
      s.reposText = 'blazeup-mobile-app:dev\n\n# ghi chú\nme/other:dev_new';
      expect(s.repos.map((r) => r.toString()), [
        'blazeupai/blazeup-mobile-app:dev',
        'me/other:dev_new',
      ]);
    });
  });

  group('dòng đầu body PR trong báo cáo', () {
    test('bỏ dòng gạch đầu dòng và dòng quá ngắn', () {
      final pr = MergedPR(
        title: 'BU-1',
        url: 'https://github.com/me/repo/pull/1',
        number: 1,
        repoName: 'repo',
        body: '- bỏ\nok\nSửa màn hình login\n- lib/a.dart (+1/-0)',
      );
      expect(pr.firstBodyLine, 'Sửa màn hình login');
      expect(
        MergedPR(
          title: 't',
          url: 'u',
          number: 2,
          repoName: 'repo',
          body: '   ',
        ).firstBodyLine,
        isNull,
      );
    });
  });
}
