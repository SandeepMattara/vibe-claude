import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import '../data/db/database.dart';
import '../data/photo_store.dart';
import '../data/repositories/task_repository.dart';
import '../domain/period.dart';
import '../domain/task_summary.dart';
import '../domain/widget_sync.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final widgetSyncProvider =
    Provider<WidgetSyncService>((ref) => const NoopWidgetSyncService());

final photoStoreProvider = Provider<PhotoStore>((ref) => PhotoStore());

final taskRepositoryProvider = Provider<TaskRepository>((ref) => TaskRepository(
      ref.watch(databaseProvider),
      ref.watch(widgetSyncProvider),
      photos: ref.watch(photoStoreProvider),
    ));

final taskProvider = StreamProvider.family<TaskItem?, String>(
    (ref, id) => ref.watch(taskRepositoryProvider).watchTask(id));

final taskEntriesProvider = StreamProvider.family<List<EntryItem>, String>(
    (ref, id) => ref.watch(taskRepositoryProvider).watchEntriesForTask(id));

/// Thư mục documents, để vẽ ảnh từ đường dẫn tương đối.
final photoBaseDirProvider = FutureProvider<String>(
    (ref) async => (await ref.watch(photoStoreProvider).base()).path);

final activeTasksProvider = StreamProvider<List<TaskItem>>(
    (ref) => ref.watch(taskRepositoryProvider).watchActiveTasks());

/// Entry của tháng hiện tại; tự đổi khi sang tháng (todayProvider đổi).
final currentMonthEntriesProvider = StreamProvider<List<EntryItem>>((ref) {
  final now = ref.watch(todayProvider);
  return ref
      .watch(taskRepositoryProvider)
      .watchEntriesIn(rangeFor(PeriodType.month, now));
});

final taskListProvider = Provider<AsyncValue<List<TaskListItem>>>((ref) {
  final tasks = ref.watch(activeTasksProvider);
  final entries = ref.watch(currentMonthEntriesProvider);
  final now = ref.watch(todayProvider);
  if (tasks.hasError) return AsyncError(tasks.error!, tasks.stackTrace!);
  if (entries.hasError) return AsyncError(entries.error!, entries.stackTrace!);
  final t = tasks.valueOrNull, e = entries.valueOrNull;
  if (t == null || e == null) return const AsyncLoading();
  return AsyncData(buildTaskList(t, e, now));
});
