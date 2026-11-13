import 'dart:developer' as dev;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/day_calendar.dart';
import '../../domain/period.dart';
import '../../domain/task_summary.dart';
import '../../domain/task_type.dart';
import '../../domain/widget_sync.dart';
import '../db/database.dart';
import '../photo_store.dart';
import '../widget/widget_tap_inbox.dart';

/// Lỗi nghiệp vụ, message hiển thị thẳng cho người dùng.
class TaskException implements Exception {
  const TaskException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Mọi thao tác ghi đi qua đây; sau mỗi lần ghi thành công gọi [_afterWrite]
/// để đồng bộ widget — UI không cần nhớ gọi sync.
class TaskRepository {
  TaskRepository(
    this._db,
    this._sync, {
    PhotoStore? photos,
    DateTime Function()? clock,
    DayCalendar Function()? calendar,
    Uuid uuid = const Uuid(),
  }) : _photos = photos,
       _now = clock ?? DateTime.now,
       _calendar = calendar ?? (() => DayCalendar.standard),
       _uuid = uuid;

  final AppDatabase _db;
  final WidgetSyncService _sync;
  final PhotoStore? _photos;
  final DateTime Function() _now;

  /// Ngày logic (GMT+7 + giờ reset) cho khóa "1 lần mỗi ngày".
  final DayCalendar Function() _calendar;
  final Uuid _uuid;

  // ---------- Đọc ----------

  Stream<List<TaskItem>> watchActiveTasks() =>
      (_db.select(_db.tasks)..where((t) => t.archived.equals(false)))
          .watch()
          .map((list) => list..sort(compareForList));

  /// Gồm cả việc đã lưu trữ (thống kê vẫn tính lịch sử của chúng).
  Stream<List<TaskItem>> watchAllTasks() => _db.select(_db.tasks).watch();

  Future<List<TaskItem>> allTasks() => _db.select(_db.tasks).get();

  Future<TaskItem?> getTask(String id) =>
      (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<TaskItem?> watchTask(String id) => (_db.select(
    _db.tasks,
  )..where((t) => t.id.equals(id))).watchSingleOrNull();

  Stream<List<EntryItem>> watchEntriesIn(DateRange range) =>
      _entriesIn(range).watch();

  Future<List<EntryItem>> entriesIn(DateRange range) => _entriesIn(range).get();

  /// Lịch sử của một việc, mới nhất trước.
  Stream<List<EntryItem>> watchEntriesForTask(String taskId) =>
      (_db.select(_db.entries)
            ..where((e) => e.taskId.equals(taskId))
            ..orderBy([(e) => OrderingTerm.desc(e.timestamp)]))
          .watch();

  SimpleSelectStatement<$EntriesTable, EntryItem> _entriesIn(DateRange r) =>
      _db.select(_db.entries)
        ..where(
          (e) =>
              e.timestamp.isBiggerOrEqualValue(isoUtc(r.start)) &
              e.timestamp.isSmallerThanValue(isoUtc(r.end)),
        )
        ..orderBy([(e) => OrderingTerm.desc(e.timestamp)]);

  // ---------- Ghi: Task ----------

  Future<TaskItem> createTask({
    required String name,
    required TaskType type,
    bool hasPrice = false,
    bool hasPhoto = false,
    bool isFavorite = false,
  }) async {
    final clean = _cleanName(name);
    await _ensureUniqueName(clean);
    final task = TaskItem(
      id: _uuid.v4(),
      name: clean,
      type: type,
      hasPrice: hasPrice,
      hasPhoto: hasPhoto,
      isFavorite: isFavorite,
      createdAt: _now(),
      archived: false,
    );
    await _db.into(_db.tasks).insert(task);
    await _afterWrite();
    return task;
  }

  /// Sửa cấu hình; Entry cũ giữ nguyên.
  Future<void> updateTask(TaskItem task) async {
    final clean = _cleanName(task.name);
    if (!task.archived) await _ensureUniqueName(clean, exceptId: task.id);
    await _db.update(_db.tasks).replace(task.copyWith(name: clean));
    await _afterWrite();
  }

  Future<void> setFavorite(String id, bool value) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(isFavorite: Value(value)),
    );
    await _afterWrite();
  }

  /// Ẩn việc nhưng giữ lịch sử cho thống kê.
  Future<void> archiveTask(String id) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      const TasksCompanion(archived: Value(true)),
    );
    await _afterWrite();
  }

  /// Xóa hẳn việc, toàn bộ Entry và file ảnh. Trả về các ảnh đã xóa.
  Future<List<String>> deleteTaskPermanently(String id) async {
    final photos = await _db.transaction(() async {
      final rows = await (_db.select(
        _db.entries,
      )..where((e) => e.taskId.equals(id) & e.photoPath.isNotNull())).get();
      await (_db.delete(_db.entries)..where((e) => e.taskId.equals(id))).go();
      await (_db.delete(_db.tasks)..where((t) => t.id.equals(id))).go();
      return [for (final r in rows) r.photoPath!];
    });
    // Xóa file sau khi DB đã commit: lỗi file không làm hỏng dữ liệu.
    await _photos?.deleteAll(photos);
    await _afterWrite();
    return photos;
  }

  // ---------- Ghi: Entry ----------

  /// Ghi một lần làm, mặc định lúc này; [at] dùng khi bổ sung lần quên ghi.
  /// Việc 1 lần/ngày đã có Entry trong ngày đó thì từ chối.
  Future<EntryItem> addEntry(
    TaskItem task, {
    int? price,
    String? photoPath,
    DateTime? at,
  }) async {
    if (task.hasPrice && (price == null || price <= 0)) {
      throw const TaskException('Số tiền phải lớn hơn 0');
    }
    final time = at ?? _now();
    final entry = EntryItem(
      id: _uuid.v4(),
      taskId: task.id,
      timestamp: time,
      price: task.hasPrice ? price : null,
      photoPath: photoPath,
    );
    await _db.transaction(() async {
      if (task.type == TaskType.oncePerDay) {
        final sameDay = await entriesIn(dayRange(time, _calendar()));
        if (sameDay.any((e) => e.taskId == task.id)) {
          throw TaskException(
            at == null
                ? 'Hôm nay việc này đã được ghi'
                : 'Ngày này việc này đã được ghi',
          );
        }
      }
      await _db.into(_db.entries).insert(entry);
    });
    await _afterWrite();
    return entry;
  }

  /// Nạp các lần bấm "+" từ widget. Không có tiền/ảnh (người dùng bổ sung
  /// sau trong app). Bỏ qua: id đã có, việc đã bị xóa, việc 1 lần/ngày đã có
  /// lần ghi trong ngày đó. Cả đợt nằm trong một transaction, sync một lần.
  Future<int> importWidgetTaps(List<WidgetTap> taps) async {
    if (taps.isEmpty) return 0;
    final cal = _calendar();
    final added = await _db.transaction(() async {
      var count = 0;
      for (final tap in taps) {
        final exists = await (_db.select(
          _db.entries,
        )..where((e) => e.id.equals(tap.id))).getSingleOrNull();
        if (exists != null) continue;
        final task = await getTask(tap.taskId);
        if (task == null) continue;
        if (task.type == TaskType.oncePerDay) {
          final sameDay = await entriesIn(dayRange(tap.at, cal));
          if (sameDay.any((e) => e.taskId == task.id)) continue;
        }
        await _db
            .into(_db.entries)
            .insert(
              EntryItem(
                id: tap.id,
                taskId: task.id,
                timestamp: tap.at,
                price: null,
                photoPath: null,
              ),
            );
        count++;
      }
      return count;
    });
    await _afterWrite();
    return added;
  }

  /// Sửa giờ/số tiền/ảnh. Ảnh cũ bị thay hoặc gỡ thì xóa file cũ.
  Future<void> updateEntry(EntryItem entry) async {
    if (entry.price != null && entry.price! <= 0) {
      throw const TaskException('Số tiền phải lớn hơn 0');
    }
    final old = await (_db.select(
      _db.entries,
    )..where((e) => e.id.equals(entry.id))).getSingleOrNull();
    if (old == null) throw const TaskException('Lần ghi này không còn nữa');
    await _db.update(_db.entries).replace(entry);
    if (old.photoPath != null && old.photoPath != entry.photoPath) {
      await _photos?.delete(old.photoPath);
    }
    await _afterWrite();
  }

  /// Xóa Entry (cũng dùng cho Hoàn tác) và file ảnh đi kèm.
  Future<void> deleteEntry(String id) async {
    final row = await (_db.select(
      _db.entries,
    )..where((e) => e.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await (_db.delete(_db.entries)..where((e) => e.id.equals(id))).go();
    await _photos?.delete(row.photoPath);
    await _afterWrite();
  }

  // ---------- Cài đặt (không ảnh hưởng widget nên không sync) ----------

  Future<String?> getSetting(String key) async => (await (_db.select(
    _db.settings,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setSetting(String key, String value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingItem(key: key, value: value));

  // ---------- Tiện ích ----------

  String _cleanName(String name) {
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) throw const TaskException('Hãy nhập tên công việc');
    return clean;
  }

  /// Không trùng tên (không phân biệt hoa thường) với việc đang hoạt động.
  Future<void> _ensureUniqueName(String name, {String? exceptId}) async {
    final active = await (_db.select(
      _db.tasks,
    )..where((t) => t.archived.equals(false))).get();
    final lower = name.toLowerCase();
    final dup = active.any(
      (t) => t.id != exceptId && t.name.trim().toLowerCase() == lower,
    );
    if (dup) throw const TaskException('Đã có việc đang hoạt động trùng tên');
  }

  /// Lỗi sync chỉ ghi log, không bao giờ làm hỏng thao tác ghi của người dùng.
  Future<void> _afterWrite() async {
    try {
      await _sync.sync();
    } catch (e, st) {
      dev.log('Widget sync lỗi', error: e, stackTrace: st, name: 'sync');
    }
  }
}
