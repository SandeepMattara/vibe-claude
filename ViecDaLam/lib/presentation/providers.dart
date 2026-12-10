import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import '../data/db/database.dart';
import '../data/photo_store.dart';
import '../data/repositories/task_repository.dart';
import '../data/widget/home_widget_sync_service.dart';
import '../data/widget/widget_tap_inbox.dart';
import '../domain/period.dart';
import '../domain/task_summary.dart';
import '../domain/widget_payload.dart';
import '../domain/widget_sync.dart';
import 'settings/settings_provider.dart';

/// main() mở DB trước (để đọc cài đặt) rồi override provider này.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Đọc lười qua ref.read lúc sync chạy (không phải lúc tạo) nên không vòng
/// lặp phụ thuộc với taskRepositoryProvider.
final Provider<WidgetSyncService> widgetSyncProvider =
    Provider<WidgetSyncService>(
      (ref) => HomeWidgetSyncService(() async {
        final repo = ref.read(taskRepositoryProvider);
        final cal = ref.read(calendarProvider);
        final now = DateTime.now();
        return buildWidgetPayload(
          tasks: await repo.allTasks(),
          monthEntries: await repo.entriesIn(
            rangeFor(PeriodType.month, now, cal),
          ),
          now: now,
          cal: cal,
          theme: ref.read(settingsProvider).theme.name,
        );
      }),
    );

final widgetTapInboxProvider = Provider<WidgetTapInbox>(
  (ref) => WidgetTapInbox(ref.watch(taskRepositoryProvider)),
);

/// iOS lưu ảnh ra file; web không có file nên lưu ảnh trong SQLite.
final photoStoreProvider = Provider<PhotoStore>(
  (ref) =>
      kIsWeb ? DbPhotoStore(ref.watch(databaseProvider)) : FilePhotoStore(),
);

final Provider<TaskRepository> taskRepositoryProvider =
    Provider<TaskRepository>(
      (ref) => TaskRepository(
        ref.watch(databaseProvider),
        ref.watch(widgetSyncProvider),
        photos: ref.watch(photoStoreProvider),
        // Đọc lịch mỗi lần ghi để luôn theo giờ reset mới nhất.
        calendar: () => ref.read(calendarProvider),
      ),
    );

final taskProvider = StreamProvider.family<TaskItem?, String>(
  (ref, id) => ref.watch(taskRepositoryProvider).watchTask(id),
);

final taskEntriesProvider = StreamProvider.family<List<EntryItem>, String>(
  (ref, id) => ref.watch(taskRepositoryProvider).watchEntriesForTask(id),
);

/// Thư mục documents, để vẽ ảnh từ đường dẫn tương đối (không dùng trên web).
final photoBaseDirProvider = FutureProvider<String>(
  (ref) async =>
      (await (ref.watch(photoStoreProvider) as FilePhotoStore).base()).path,
);

/// Bytes ảnh trên web (đọc từ SQLite).
final photoBytesProvider = FutureProvider.family<Uint8List?, String>(
  (ref, path) => ref.watch(photoStoreProvider).readBytes(path),
);

final activeTasksProvider = StreamProvider<List<TaskItem>>(
  (ref) => ref.watch(taskRepositoryProvider).watchActiveTasks(),
);

/// Entry của tháng hiện tại; tự đổi khi sang tháng (todayProvider đổi).
final currentMonthEntriesProvider = StreamProvider<List<EntryItem>>((ref) {
  final now = ref.watch(todayProvider);
  final cal = ref.watch(calendarProvider);
  return ref
      .watch(taskRepositoryProvider)
      .watchEntriesIn(rangeFor(PeriodType.month, now, cal));
});

final taskListProvider = Provider<AsyncValue<List<TaskListItem>>>((ref) {
  final tasks = ref.watch(activeTasksProvider);
  final entries = ref.watch(currentMonthEntriesProvider);
  final now = ref.watch(todayProvider);
  if (tasks.hasError) return AsyncError(tasks.error!, tasks.stackTrace!);
  if (entries.hasError) return AsyncError(entries.error!, entries.stackTrace!);
  final t = tasks.valueOrNull, e = entries.valueOrNull;
  if (t == null || e == null) return const AsyncLoading();
  return AsyncData(buildTaskList(t, e, now, ref.watch(calendarProvider)));
});
