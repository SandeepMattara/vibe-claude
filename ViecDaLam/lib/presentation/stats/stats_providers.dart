import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/today.dart';
import '../../data/db/database.dart';
import '../../domain/period.dart';
import '../../domain/stats.dart';
import '../providers.dart';

class StatsFilter {
  const StatsFilter(this.type, this.anchor);
  final PeriodType type;
  final DateTime anchor;

  DateRange get range => rangeFor(type, anchor);
}

class StatsFilterNotifier extends Notifier<StatsFilter> {
  @override
  StatsFilter build() => StatsFilter(PeriodType.week, ref.read(todayProvider));

  void setType(PeriodType type) => state = StatsFilter(type, state.anchor);

  void shift(int delta) => state = StatsFilter(
    state.type,
    shiftPeriod(state.type, state.anchor, delta),
  );

  void goToNow() => state = StatsFilter(state.type, DateTime.now());
}

final statsFilterProvider = NotifierProvider<StatsFilterNotifier, StatsFilter>(
  StatsFilterNotifier.new,
);

final _allTasksProvider = StreamProvider<List<TaskItem>>(
  (ref) => ref.watch(taskRepositoryProvider).watchAllTasks(),
);

final _periodEntriesProvider = StreamProvider<List<EntryItem>>((ref) {
  final range = ref.watch(statsFilterProvider.select((f) => f.range));
  return ref.watch(taskRepositoryProvider).watchEntriesIn(range);
});

final periodStatsProvider = Provider<AsyncValue<PeriodStats>>((ref) {
  final tasks = ref.watch(_allTasksProvider);
  final entries = ref.watch(_periodEntriesProvider);
  final range = ref.watch(statsFilterProvider).range;
  if (tasks.hasError) return AsyncError(tasks.error!, tasks.stackTrace!);
  if (entries.hasError) return AsyncError(entries.error!, entries.stackTrace!);
  final t = tasks.valueOrNull, e = entries.valueOrNull;
  if (t == null || e == null) return const AsyncLoading();
  return AsyncData(buildStats(t, e, range));
});

/// "Nhóm theo loại", mặc định tắt, ghi nhớ trong bảng Settings.
class GroupByTypeNotifier extends Notifier<bool> {
  static const _key = 'stats.groupByType';

  @override
  bool build() {
    ref.read(taskRepositoryProvider).getSetting(_key).then((v) {
      if (v != null) state = v == 'true';
    });
    return false;
  }

  void set(bool value) {
    state = value;
    ref.read(taskRepositoryProvider).setSetting(_key, '$value');
  }
}

final groupByTypeProvider = NotifierProvider<GroupByTypeNotifier, bool>(
  GroupByTypeNotifier.new,
);
