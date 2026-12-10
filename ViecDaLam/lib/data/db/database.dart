import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/task_type.dart';

part 'database.g.dart';

/// Lưu thời điểm dạng ISO 8601 theo UTC, độ chính xác mili giây.
/// Chuỗi luôn cùng độ dài nên so sánh chuỗi = so sánh thời gian,
/// và đổi múi giờ không làm sai dữ liệu (đọc ra sẽ đổi về giờ địa phương).
String isoUtc(DateTime t) => DateTime.fromMillisecondsSinceEpoch(
  t.millisecondsSinceEpoch,
  isUtc: true,
).toIso8601String();

class IsoDateTimeConverter extends TypeConverter<DateTime, String> {
  const IsoDateTimeConverter();

  @override
  DateTime fromSql(String fromDb) => DateTime.parse(fromDb).toLocal();

  @override
  String toSql(DateTime value) => isoUtc(value);
}

class TaskTypeConverter extends TypeConverter<TaskType, String> {
  const TaskTypeConverter();

  @override
  TaskType fromSql(String fromDb) => TaskType.fromCode(fromDb);

  @override
  String toSql(TaskType value) => value.code;
}

@DataClassName('TaskItem')
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text().map(const TaskTypeConverter())();
  BoolColumn get hasPrice => boolean().withDefault(const Constant(false))();
  BoolColumn get hasPhoto => boolean().withDefault(const Constant(false))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  TextColumn get createdAt => text().map(const IsoDateTimeConverter())();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('EntryItem')
@TableIndex(name: 'idx_entries_timestamp', columns: {#timestamp})
@TableIndex(name: 'idx_entries_task', columns: {#taskId})
class Entries extends Table {
  TextColumn get id => text()();
  TextColumn get taskId => text().references(Tasks, #id)();
  TextColumn get timestamp => text().map(const IsoDateTimeConverter())();
  IntColumn get price => integer().nullable()();

  /// Đường dẫn TƯƠNG ĐỐI so với thư mục documents (container iOS đổi sau update).
  TextColumn get photoPath => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Cài đặt dạng khóa-giá trị (nhóm theo loại, lần sao lưu gần nhất...).
@DataClassName('SettingItem')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Tasks, Entries, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              name: 'viec_cua_toi',
              // Web: sqlite3.wasm + drift_worker.js nằm trong thư mục web/.
              web: DriftWebOptions(
                sqlite3Wasm: Uri.parse('sqlite3.wasm'),
                driftWorker: Uri.parse('drift_worker.js'),
              ),
            ),
      );

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(settings);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
