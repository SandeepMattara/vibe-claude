import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day_calendar.dart';
import '../../core/today.dart';
import '../../data/db/database.dart';
import '../../domain/period.dart';
import '../../domain/stats.dart';
import '../providers.dart';
import '../settings/settings_provider.dart';

class StatsFilter {
  const StatsFilter(this.type, this.anchor, this.cal);
  final PeriodType type;
  final DateTime anchor;
  final DayCalendar cal;

  DateRange get range => rangeFor(type, anchor, cal);

  StatsFilter copyWith({PeriodType? type, DateTime? anchor}) =>
      StatsFilter(type ?? this.type, anchor ?? this.anchor, cal);
}

class StatsFilterNotifier extends Notifier<StatsFilter> {
  @override
  StatsFilter build() => StatsFilter(
    PeriodType.week,
    ref.read(todayProvider),
    ref.watch(calendarProvider),
  );

  void setType(PeriodType type) => state = state.copyWith(type: type);

  void shift(int delta) => state = state.copyWith(
    anchor: shiftPeriod(state.type, state.anchor, delta, state.cal),
  );

  void goToNow() => state = state.copyWith(anchor: DateTime.now());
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
