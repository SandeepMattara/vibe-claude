import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viec_cua_toi/core/day_calendar.dart';
import 'package:viec_cua_toi/data/db/database.dart';
import 'package:viec_cua_toi/data/repositories/task_repository.dart';
import 'package:viec_cua_toi/domain/period.dart';
import 'package:viec_cua_toi/domain/task_summary.dart';
import 'package:viec_cua_toi/domain/task_type.dart';
import 'package:viec_cua_toi/domain/widget_sync.dart';

/// Đếm số lần sync được gọi.
class FakeSync implements WidgetSyncService {
  int calls = 0;
  bool fail = false;
  @override
  Future<void> sync() async {
    calls++;
    if (fail) throw Exception('sync hỏng');
  }
}

const cal = DayCalendar.standard;

void main() {
  late AppDatabase db;
  late FakeSync sync;
  late DateTime now;
  late TaskRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    sync = FakeSync();
    now = DateTime(2026, 11, 12, 9, 30);
    repo = TaskRepository(db, sync, clock: () => now);
  });
  tearDown(() => db.close());

  test('tên trùng (không phân biệt hoa thường) bị từ chối', () async {
    await repo.createTask(name: 'Tập yoga', type: TaskType.oncePerDay);
    expect(
      () => repo.createTask(name: '  tập   YOGA ', type: TaskType.repeating),
      throwsA(isA<TaskException>()),
    );
    expect(
      () => repo.createTask(name: '   ', type: TaskType.repeating),
      throwsA(isA<TaskException>()),
    );
  });

  test('tên của việc đã lưu trữ được dùng lại', () async {
    final t = await repo.createTask(name: 'Chạy bộ', type: TaskType.repeating);
    await repo.archiveTask(t.id);
    await repo.createTask(name: 'Chạy bộ', type: TaskType.repeating);
  });

  test('khóa 1 lần mỗi ngày, mở lại sau 00:00', () async {
    final t = await repo.createTask(name: 'Yoga', type: TaskType.oncePerDay);
    await repo.addEntry(t);
    expect(() => repo.addEntry(t), throwsA(isA<TaskException>()));

    var entries = await repo.entriesIn(rangeFor(PeriodType.month, now, cal));
    expect(isLockedToday(t, entries, now, cal), isTrue);

    now = DateTime(2026, 11, 13, 0, 0, 1);
    expect(isLockedToday(t, entries, now, cal), isFalse);
    await repo.addEntry(t);
    entries = await repo.entriesIn(rangeFor(PeriodType.month, now, cal));
    expect(entries.length, 2);
  });

  test('việc lặp lại không giới hạn', () async {
    final t = await repo.createTask(
      name: 'Uống nước',
      type: TaskType.repeating,
    );
    for (var i = 0; i < 5; i++) {
      await repo.addEntry(t);
    }
    final e = await repo.entriesIn(dayRange(now, cal));
    expect(isLockedToday(t, e, now, cal), isFalse);
    expect(statFor(t.id, e, dayRange(now, cal)).count, 5);
  });

  test('giá tiền bắt buộc > 0 và tổng tiền đúng', () async {
    final t = await repo.createTask(
      name: 'Mua áo',
      type: TaskType.repeating,
      hasPrice: true,
    );
    expect(() => repo.addEntry(t), throwsA(isA<TaskException>()));
    expect(() => repo.addEntry(t, price: 0), throwsA(isA<TaskException>()));
    expect(() => repo.addEntry(t, price: -5), throwsA(isA<TaskException>()));
    await repo.addEntry(t, price: 200000);
    await repo.addEntry(t, price: 250000);
    final e = await repo.entriesIn(rangeFor(PeriodType.week, now, cal));
    final s = statFor(t.id, e, rangeFor(PeriodType.week, now, cal));
    expect(s.count, 2);
    expect(s.total, 450000);
    expect(s.average, 225000);
  });

  test('count theo tuần/tháng/năm', () async {
    final t = await repo.createTask(name: 'Đọc sách', type: TaskType.repeating);
    for (final d in [
      DateTime(2026, 11, 8, 23), // CN tuần trước
      DateTime(2026, 11, 9, 0, 1), // T2 tuần này
      DateTime(2026, 11, 12, 9),
      DateTime(2026, 10, 31, 22), // tháng trước
      DateTime(2025, 12, 31, 23), // năm trước
    ]) {
      now = d;
      await repo.addEntry(t);
    }
    now = DateTime(2026, 11, 12, 10);
    final all = await repo.entriesIn(DateRange(DateTime(2000), DateTime(2100)));
    expect(statFor(t.id, all, rangeFor(PeriodType.week, now, cal)).count, 2);
    expect(statFor(t.id, all, rangeFor(PeriodType.month, now, cal)).count, 3);
    expect(statFor(t.id, all, rangeFor(PeriodType.year, now, cal)).count, 4);
  });

  test('danh sách: favorite lên trên, rồi theo ngày tạo', () async {
    final a = await repo.createTask(name: 'A', type: TaskType.repeating);
    now = now.add(const Duration(minutes: 1));
    final b = await repo.createTask(name: 'B', type: TaskType.repeating);
    now = now.add(const Duration(minutes: 1));
    final c = await repo.createTask(name: 'C', type: TaskType.repeating);
    await repo.setFavorite(c.id, true);
    final list = await repo.watchActiveTasks().first;
    expect(list.map((t) => t.name), ['C', 'A', 'B']);
    await repo.archiveTask(a.id);
    expect((await repo.watchActiveTasks().first).map((t) => t.id), [
      c.id,
      b.id,
    ]);
  });

  test('sync được gọi sau mỗi thao tác ghi', () async {
    final t = await repo.createTask(
      name: 'X',
      type: TaskType.repeating,
      hasPrice: true,
    );
    expect(sync.calls, 1);
    await repo.updateTask(t.copyWith(name: 'Y'));
    expect(sync.calls, 2);
    await repo.setFavorite(t.id, true);
    expect(sync.calls, 3);
    final e = await repo.addEntry(t, price: 1000);
    expect(sync.calls, 4);
    await repo.deleteEntry(e.id); // Hoàn tác
    expect(sync.calls, 5);
    await repo.archiveTask(t.id);
    expect(sync.calls, 6);
    await repo.deleteTaskPermanently(t.id);
    expect(sync.calls, 7);
  });

  test('sync lỗi không làm hỏng thao tác ghi', () async {
    sync.fail = true;
    final t = await repo.createTask(name: 'Z', type: TaskType.repeating);
    await repo.addEntry(t);
    expect(await repo.entriesIn(dayRange(now, cal)), hasLength(1));
  });

  test('xóa hẳn việc xóa luôn entry và trả về ảnh', () async {
    final t = await repo.createTask(
      name: 'Ảnh',
      type: TaskType.repeating,
      hasPhoto: true,
    );
    await repo.addEntry(t, photoPath: 'photos/a.jpg');
    await repo.addEntry(t);
    final photos = await repo.deleteTaskPermanently(t.id);
    expect(photos, ['photos/a.jpg']);
    expect(await repo.entriesIn(dayRange(now, cal)), isEmpty);
    expect(await repo.getTask(t.id), isNull);
  });

  test('thời điểm lưu UTC, đọc ra đúng giờ địa phương', () async {
    final t = await repo.createTask(name: 'Giờ', type: TaskType.repeating);
    final e = await repo.addEntry(t);
    final back = (await repo.entriesIn(dayRange(now, cal))).single;
    expect(back.timestamp, e.timestamp);
    expect(back.timestamp.isUtc, isFalse);
  });
}
