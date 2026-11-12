import 'dart:developer' as dev;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/period.dart';
import '../../domain/task_summary.dart';
import '../../domain/task_type.dart';
import '../../domain/widget_sync.dart';
import '../db/database.dart';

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
    DateTime Function()? clock,
    Uuid uuid = const Uuid(),
  })  : _now = clock ?? DateTime.now,
        _uuid = uuid;

  final AppDatabase _db;
  final WidgetSyncService _sync;
  final DateTime Function() _now;
  final Uuid _uuid;

  // ---------- Đọc ----------

  Stream<List<TaskItem>> watchActiveTasks() =>
      (_db.select(_db.tasks)..where((t) => t.archived.equals(false)))
          .watch()
          .map((list) => list..sort(compareForList));

  Future<List<TaskItem>> allTasks() => _db.select(_db.tasks).get();

  Future<TaskItem?> getTask(String id) =>
      (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<List<EntryItem>> watchEntriesIn(DateRange range) =>
      _entriesIn(range).watch();

  Future<List<EntryItem>> entriesIn(DateRange range) => _entriesIn(range).get();

  SimpleSelectStatement<$EntriesTable, EntryItem> _entriesIn(DateRange r) =>
      _db.select(_db.entries)
        ..where((e) =>
            e.timestamp.isBiggerOrEqualValue(isoUtc(r.start)) &
            e.timestamp.isSmallerThanValue(isoUtc(r.end)))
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
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
        .write(TasksCompanion(isFavorite: Value(value)));
    await _afterWrite();
  }

  /// Ẩn việc nhưng giữ lịch sử cho thống kê.
  Future<void> archiveTask(String id) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
        .write(const TasksCompanion(archived: Value(true)));
    await _afterWrite();
  }

  /// Xóa hẳn việc và toàn bộ Entry. Trả về các đường dẫn ảnh để tầng ảnh xóa file.
  Future<List<String>> deleteTaskPermanently(String id) async {
    final photos = await _db.transaction(() async {
      final rows = await (_db.select(_db.entries)
            ..where((e) => e.taskId.equals(id) & e.photoPath.isNotNull()))
          .get();
      await (_db.delete(_db.entries)..where((e) => e.taskId.equals(id))).go();
      await (_db.delete(_db.tasks)..where((t) => t.id.equals(id))).go();
      return [for (final r in rows) r.photoPath!];
    });
    await _afterWrite();
    return photos;
  }

  // ---------- Ghi: Entry ----------

  /// Ghi một lần làm. Việc 1 lần/ngày đã làm hôm nay thì từ chối.
  Future<EntryItem> addEntry(TaskItem task,
      {int? price, String? photoPath}) async {
    if (task.hasPrice && (price == null || price <= 0)) {
      throw const TaskException('Số tiền phải lớn hơn 0');
    }
    final now = _now();
    final entry = EntryItem(
      id: _uuid.v4(),
      taskId: task.id,
      timestamp: now,
      price: task.hasPrice ? price : null,
      photoPath: photoPath,
    );
    await _db.transaction(() async {
      if (task.type == TaskType.oncePerDay) {
        final today = await entriesIn(dayRange(now));
        if (today.any((e) => e.taskId == task.id)) {
          throw const TaskException('Hôm nay việc này đã được ghi');
        }
      }
      await _db.into(_db.entries).insert(entry);
    });
    await _afterWrite();
    return entry;
  }

  /// Xóa Entry (cũng dùng cho Hoàn tác). Trả về photoPath nếu có.
  Future<String?> deleteEntry(String id) async {
    final row = await (_db.select(_db.entries)..where((e) => e.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    await (_db.delete(_db.entries)..where((e) => e.id.equals(id))).go();
    await _afterWrite();
    return row.photoPath;
  }

  // ---------- Tiện ích ----------

  String _cleanName(String name) {
    final clean = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) throw const TaskException('Hãy nhập tên công việc');
    return clean;
  }

  /// Không trùng tên (không phân biệt hoa thường) với việc đang hoạt động.
  Future<void> _ensureUniqueName(String name, {String? exceptId}) async {
    final active = await (_db.select(_db.tasks)
          ..where((t) => t.archived.equals(false)))
        .get();
    final lower = name.toLowerCase();
    final dup = active.any(
        (t) => t.id != exceptId && t.name.trim().toLowerCase() == lower);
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
