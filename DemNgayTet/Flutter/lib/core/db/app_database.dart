import 'dart:async';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/lunar/lunar_core.dart';
import '../../features/family/models/family_models.dart';

class AppDatabase {
  AppDatabase._();
  static final instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'dem_ngay_tet.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE persons (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        relation TEXT NOT NULL,
        saintName TEXT,
        dharmaName TEXT,
        birthCalType TEXT,
        birthDay INTEGER,
        birthMonth INTEGER,
        birthYear INTEGER,
        birthLeap INTEGER DEFAULT 0,
        deathCalType TEXT,
        deathDay INTEGER,
        deathMonth INTEGER,
        deathYear INTEGER,
        deathLeap INTEGER DEFAULT 0,
        note TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE family_events (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        personId TEXT,
        dateCalType TEXT NOT NULL,
        dateDay INTEGER NOT NULL,
        dateMonth INTEGER NOT NULL,
        dateYear INTEGER,
        dateLeap INTEGER DEFAULT 0,
        repeatYearly INTEGER DEFAULT 1,
        timeHour INTEGER,
        timeMinute INTEGER,
        location TEXT,
        note TEXT,
        checklistJson TEXT,
        generatedFrom TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE ledger_entries (
        id TEXT PRIMARY KEY,
        eventId TEXT NOT NULL,
        personName TEXT NOT NULL,
        amount REAL NOT NULL,
        direction TEXT NOT NULL,
        note TEXT
      )
    ''');
  }

  // ── Persons ─────────────────────────────────────────────────────────────

  Future<List<Person>> allPersons() async {
    final rows = await (await db).query('persons', orderBy: 'name ASC');
    return rows.map(Person.fromRow).toList();
  }

  Future<Person?> personById(String id) async {
    final rows = await (await db).query('persons', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Person.fromRow(rows.first);
  }

  Future<void> savePerson(Person p) async {
    final d = await db;
    await d.insert('persons', p.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
    await _regeneratePersonEvents(d, p);
  }

  Future<void> deletePerson(String id) async {
    final d = await db;
    await d.delete('persons', where: 'id = ?', whereArgs: [id]);
    await d.delete('family_events', where: 'generatedFrom = ?', whereArgs: [id]);
  }

  // ── Family Events ────────────────────────────────────────────────────────

  Future<List<FamilyEvent>> allFamilyEvents() async {
    final rows = await (await db).query('family_events', orderBy: 'dateMonth ASC, dateDay ASC');
    return rows.map(FamilyEvent.fromRow).toList();
  }

  Future<List<FamilyEvent>> eventsForMonth(int year, int month) async {
    final all = await allFamilyEvents();
    final result = <FamilyEvent>[];
    for (final e in all) {
      final date = e.solarDateInYear(year);
      if (date != null && date.month == month) result.add(e);
    }
    return result;
  }

  Future<List<FamilyEvent>> eventsForDay(DateTime day) async {
    final all = await allFamilyEvents();
    final result = <FamilyEvent>[];
    for (final e in all) {
      final date = e.solarDateInYear(day.year);
      if (date != null && date.month == day.month && date.day == day.day) {
        result.add(e);
      }
    }
    return result;
  }

  Future<void> saveFamilyEvent(FamilyEvent e) async {
    await (await db).insert('family_events', e.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteFamilyEvent(String id) async {
    await (await db).delete('family_events', where: 'id = ?', whereArgs: [id]);
  }

  // ── Ledger ───────────────────────────────────────────────────────────────

  Future<List<LedgerEntry>> ledgerForEvent(String eventId) async {
    final rows = await (await db).query('ledger_entries', where: 'eventId = ?', whereArgs: [eventId]);
    return rows.map(LedgerEntry.fromRow).toList();
  }

  Future<void> saveLedgerEntry(LedgerEntry e) async {
    await (await db).insert('ledger_entries', e.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteLedgerEntry(String id) async {
    await (await db).delete('ledger_entries', where: 'id = ?', whereArgs: [id]);
  }

  // ── Backup ───────────────────────────────────────────────────────────────

  static const _backupTables = {'persons': 'persons', 'familyEvents': 'family_events', 'ledger': 'ledger_entries'};

  /// Raw rows of every user table, keyed like the backup JSON.
  Future<Map<String, List<Map<String, Object?>>>> exportAll() async {
    final d = await db;
    return {
      for (final e in _backupTables.entries) e.key: await d.query(e.value),
    };
  }

  /// Upserts rows by id; [replace] clears the tables first. Unknown columns are dropped.
  Future<void> importAll(Map<String, dynamic> data, {bool replace = false}) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final e in _backupTables.entries) {
        final cols = (await txn.rawQuery('PRAGMA table_info(${e.value})')).map((r) => r['name'] as String).toSet();
        if (replace) await txn.delete(e.value);
        for (final row in (data[e.key] as List? ?? const [])) {
          if (row is! Map) continue;
          final clean = {for (final kv in row.entries) if (cols.contains(kv.key)) kv.key as String: kv.value};
          if (clean['id'] == null) continue;
          await txn.insert(e.value, clean, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  // ── Auto-generate events from Person ─────────────────────────────────────

  Future<void> _regeneratePersonEvents(Database d, Person p) async {
    await d.delete('family_events', where: 'generatedFrom = ?', whereArgs: [p.id]);

    if (p.birthDay != null && p.birthMonth != null) {
      final e = FamilyEvent(
        id: '${p.id}_birth',
        type: FamilyEventType.sinhNhat,
        title: 'Sinh nhật ${p.name}',
        personId: p.id,
        dateCalType: p.birthCalType ?? 'solar',
        dateDay: p.birthDay!,
        dateMonth: p.birthMonth!,
        dateYear: null,
        dateLeap: p.birthLeap,
        repeatYearly: true,
        generatedFrom: p.id,
      );
      await d.insert('family_events', e.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
    }

    if (p.deathDay != null && p.deathMonth != null && p.deathYear != null) {
      final baseSolar = p.deathCalType == 'lunar'
          ? LunarCore.toSolar(p.deathDay!, p.deathMonth!, p.deathYear!, leap: p.deathLeap)
          : DateTime(p.deathYear!, p.deathMonth!, p.deathDay!);

      if (baseSolar != null) {
        // Cúng thất: 7, 14, 21, 28, 35, 42, 49 ngày
        const weeks = [7, 14, 21, 28, 35, 42, 49];
        const weekNames = ['Tuần 1', 'Tuần 2', 'Tuần 3', 'Tuần 4', 'Tuần 5', 'Tuần 6', '49 ngày'];
        for (var i = 0; i < weeks.length; i++) {
          final d2 = baseSolar.add(Duration(days: weeks[i]));
          final e = FamilyEvent(
            id: '${p.id}_week${weeks[i]}',
            type: FamilyEventType.leGiaTien,
            title: 'Cúng ${weekNames[i]} ${p.name}',
            personId: p.id,
            dateCalType: 'solar',
            dateDay: d2.day,
            dateMonth: d2.month,
            dateYear: d2.year,
            repeatYearly: false,
            generatedFrom: p.id,
          );
          await d.insert('family_events', e.toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
        }

        // 100 ngày
        final d100 = baseSolar.add(const Duration(days: 100));
        await d.insert('family_events', FamilyEvent(
          id: '${p.id}_100days',
          type: FamilyEventType.leGiaTien,
          title: 'Cúng 100 ngày ${p.name}',
          personId: p.id,
          dateCalType: 'solar',
          dateDay: d100.day,
          dateMonth: d100.month,
          dateYear: d100.year,
          repeatYearly: false,
          generatedFrom: p.id,
        ).toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

        // Giỗ đầu (1 năm âm lịch từ ngày mất)
        final gioLunarDay = p.deathCalType == 'lunar' ? p.deathDay! : LunarCore.fromSolar(baseSolar).day;
        final gioLunarMonth = p.deathCalType == 'lunar' ? p.deathMonth! : LunarCore.fromSolar(baseSolar).month;
        await d.insert('family_events', FamilyEvent(
          id: '${p.id}_gio_dau',
          type: FamilyEventType.gioDau,
          title: 'Giỗ đầu ${p.name}',
          personId: p.id,
          dateCalType: 'lunar',
          dateDay: gioLunarDay,
          dateMonth: gioLunarMonth,
          dateYear: null,
          repeatYearly: false,
          generatedFrom: p.id,
        ).toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

        // Giỗ hết / Mãn tang (2 năm)
        await d.insert('family_events', FamilyEvent(
          id: '${p.id}_gio_het',
          type: FamilyEventType.gioHet,
          title: 'Giỗ hết ${p.name}',
          personId: p.id,
          dateCalType: 'lunar',
          dateDay: gioLunarDay,
          dateMonth: gioLunarMonth,
          dateYear: null,
          repeatYearly: false,
          generatedFrom: p.id,
        ).toRow(), conflictAlgorithm: ConflictAlgorithm.replace);

        // Giỗ hằng năm (từ năm thứ 3 trở đi — repeatYearly)
        await d.insert('family_events', FamilyEvent(
          id: '${p.id}_gio',
          type: FamilyEventType.gio,
          title: 'Giỗ ${p.name}',
          personId: p.id,
          dateCalType: 'lunar',
          dateDay: gioLunarDay,
          dateMonth: gioLunarMonth,
          dateYear: null,
          repeatYearly: true,
          generatedFrom: p.id,
        ).toRow(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
  }
}
