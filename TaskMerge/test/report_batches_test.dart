import 'package:flutter_test/flutter_test.dart';
import 'package:task_merge/core/github_api.dart';
import 'package:task_merge/ui/home_page.dart';

/// Báo cáo theo đợt: còn ≤ 15 item thì báo hết, còn > 15 thì báo 10.

List<MergedPR> _prs(int n) => [
  for (var i = n; i >= 1; i--) // newest first, as GitHub returns them
    MergedPR(
      title: 'PR $i',
      url: 'https://github.com/x/y/pull/$i',
      number: i,
      repoName: 'y',
      mergedAt: DateTime(2026, 12, 15, 8).add(Duration(minutes: i)),
    ),
];

List<int> _sizes(int n) => [for (final b in reportBatches(_prs(n))) b.length];

void main() {
  test('examples from the request', () {
    expect(_sizes(13), [13]);
    expect(_sizes(16), [10, 6]);
    expect(_sizes(21), [10, 11]);
    expect(_sizes(26), [10, 10, 6]);
  });

  test('edges', () {
    expect(_sizes(0), isEmpty);
    expect(_sizes(1), [1]);
    expect(_sizes(15), [15]);
    expect(_sizes(25), [10, 15]);
    expect(_sizes(40), [10, 10, 10, 10]);
  });

  test('oldest merged first; later batches are later PRs', () {
    final b = reportBatches(_prs(16));
    expect(b.first.first.number, 1);
    expect(b.last.last.number, 16);
  });

  test('labels note what is left', () {
    final b = reportBatches(_prs(26));
    expect(reportBatchLabel(b, 0), 'Đợt 1/3 · 10 item · còn 16 item báo sau');
    expect(reportBatchLabel(b, 1), 'Đợt 2/3 · 10 item · còn 6 item báo sau');
    expect(reportBatchLabel(b, 2), 'Đợt 3/3 · 6 item · đợt cuối');
    expect(reportBatchLabel(reportBatches(_prs(13)), 0), '13 item');
  });
}
