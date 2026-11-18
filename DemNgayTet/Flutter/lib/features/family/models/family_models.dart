import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/lunar/lunar_core.dart';

enum FamilyEventType {
  gio,
  gioDau,
  gioHet,
  cuoi,
  hoi,
  sinhNhat,
  kyNiem,
  dayThang,
  ruaToi,
  themSuc,
  bonMang,
  leGiaTien,
  khac,
}

extension FamilyEventTypeExt on FamilyEventType {
  String get nameVi => const {
    FamilyEventType.gio: 'Giỗ',
    FamilyEventType.gioDau: 'Giỗ đầu',
    FamilyEventType.gioHet: 'Giỗ hết / Mãn tang',
    FamilyEventType.cuoi: 'Đám cưới',
    FamilyEventType.hoi: 'Đám hỏi',
    FamilyEventType.sinhNhat: 'Sinh nhật',
    FamilyEventType.kyNiem: 'Kỷ niệm ngày cưới',
    FamilyEventType.dayThang: 'Đầy tháng / Thôi nôi',
    FamilyEventType.ruaToi: 'Rửa tội',
    FamilyEventType.themSuc: 'Thêm sức',
    FamilyEventType.bonMang: 'Bổn mạng',
    FamilyEventType.leGiaTien: 'Lễ gia tiên',
    FamilyEventType.khac: 'Khác',
  }[this]!;

  IconData get icon => const {
    FamilyEventType.gio: Icons.local_fire_department,
    FamilyEventType.gioDau: Icons.local_fire_department,
    FamilyEventType.gioHet: Icons.local_fire_department,
    FamilyEventType.cuoi: Icons.favorite,
    FamilyEventType.hoi: Icons.ring_volume,
    FamilyEventType.sinhNhat: Icons.cake,
    FamilyEventType.kyNiem: Icons.star,
    FamilyEventType.dayThang: Icons.child_care,
    FamilyEventType.ruaToi: Icons.water_drop,
    FamilyEventType.themSuc: Icons.auto_awesome,
    FamilyEventType.bonMang: Icons.church,
    FamilyEventType.leGiaTien: Icons.home,
    FamilyEventType.khac: Icons.event,
  }[this]!;

  Color get color => const {
    FamilyEventType.gio: Color(0xFFFF6D00),
    FamilyEventType.gioDau: Color(0xFFFF6D00),
    FamilyEventType.gioHet: Color(0xFFFF6D00),
    FamilyEventType.cuoi: Color(0xFFE91E63),
    FamilyEventType.hoi: Color(0xFFF44336),
    FamilyEventType.sinhNhat: Color(0xFF2196F3),
    FamilyEventType.kyNiem: Color(0xFFFFC107),
    FamilyEventType.dayThang: Color(0xFF9C27B0),
    FamilyEventType.ruaToi: Color(0xFF00BCD4),
    FamilyEventType.themSuc: Color(0xFF3F51B5),
    FamilyEventType.bonMang: Color(0xFF009688),
    FamilyEventType.leGiaTien: Color(0xFF795548),
    FamilyEventType.khac: Color(0xFF9E9E9E),
  }[this]!;

  String get key => name;

  static FamilyEventType fromKey(String key) =>
      FamilyEventType.values.firstWhere((e) => e.name == key, orElse: () => FamilyEventType.khac);
}

class Person {
  Person({
    required this.id,
    required this.name,
    required this.relation,
    this.saintName,
    this.dharmaName,
    this.birthCalType,
    this.birthDay,
    this.birthMonth,
    this.birthYear,
    this.birthLeap = false,
    this.deathCalType,
    this.deathDay,
    this.deathMonth,
    this.deathYear,
    this.deathLeap = false,
    this.note,
  });

  final String id;
  final String name;
  final String relation;
  final String? saintName;
  final String? dharmaName;
  final String? birthCalType;
  final int? birthDay;
  final int? birthMonth;
  final int? birthYear;
  final bool birthLeap;
  final String? deathCalType;
  final int? deathDay;
  final int? deathMonth;
  final int? deathYear;
  final bool deathLeap;
  final String? note;

  Map<String, dynamic> toRow() => {
    'id': id,
    'name': name,
    'relation': relation,
    'saintName': saintName,
    'dharmaName': dharmaName,
    'birthCalType': birthCalType,
    'birthDay': birthDay,
    'birthMonth': birthMonth,
    'birthYear': birthYear,
    'birthLeap': birthLeap ? 1 : 0,
    'deathCalType': deathCalType,
    'deathDay': deathDay,
    'deathMonth': deathMonth,
    'deathYear': deathYear,
    'deathLeap': deathLeap ? 1 : 0,
    'note': note,
  };

  static Person fromRow(Map<String, dynamic> r) => Person(
    id: r['id'] as String,
    name: r['name'] as String,
    relation: r['relation'] as String,
    saintName: r['saintName'] as String?,
    dharmaName: r['dharmaName'] as String?,
    birthCalType: r['birthCalType'] as String?,
    birthDay: r['birthDay'] as int?,
    birthMonth: r['birthMonth'] as int?,
    birthYear: r['birthYear'] as int?,
    birthLeap: (r['birthLeap'] as int? ?? 0) == 1,
    deathCalType: r['deathCalType'] as String?,
    deathDay: r['deathDay'] as int?,
    deathMonth: r['deathMonth'] as int?,
    deathYear: r['deathYear'] as int?,
    deathLeap: (r['deathLeap'] as int? ?? 0) == 1,
    note: r['note'] as String?,
  );

  Person copyWith({
    String? id, String? name, String? relation,
    String? saintName, String? dharmaName,
    String? birthCalType, int? birthDay, int? birthMonth, int? birthYear, bool? birthLeap,
    String? deathCalType, int? deathDay, int? deathMonth, int? deathYear, bool? deathLeap,
    String? note,
  }) => Person(
    id: id ?? this.id,
    name: name ?? this.name,
    relation: relation ?? this.relation,
    saintName: saintName ?? this.saintName,
    dharmaName: dharmaName ?? this.dharmaName,
    birthCalType: birthCalType ?? this.birthCalType,
    birthDay: birthDay ?? this.birthDay,
    birthMonth: birthMonth ?? this.birthMonth,
    birthYear: birthYear ?? this.birthYear,
    birthLeap: birthLeap ?? this.birthLeap,
    deathCalType: deathCalType ?? this.deathCalType,
    deathDay: deathDay ?? this.deathDay,
    deathMonth: deathMonth ?? this.deathMonth,
    deathYear: deathYear ?? this.deathYear,
    deathLeap: deathLeap ?? this.deathLeap,
    note: note ?? this.note,
  );
}

class FamilyEvent {
  FamilyEvent({
    required this.id,
    required this.type,
    required this.title,
    this.personId,
    required this.dateCalType,
    required this.dateDay,
    required this.dateMonth,
    this.dateYear,
    this.dateLeap = false,
    this.repeatYearly = true,
    this.timeHour,
    this.timeMinute,
    this.location,
    this.note,
    this.checklist = const [],
    this.generatedFrom,
  });

  final String id;
  final FamilyEventType type;
  final String title;
  final String? personId;
  final String dateCalType;
  final int dateDay;
  final int dateMonth;
  final int? dateYear;
  final bool dateLeap;
  final bool repeatYearly;
  final int? timeHour;
  final int? timeMinute;
  final String? location;
  final String? note;
  final List<String> checklist;
  final String? generatedFrom;

  /// Returns the solar date this event falls on in [year].
  /// Returns null if the event doesn't apply (e.g. one-time event in another year).
  DateTime? solarDateInYear(int year) {
    if (!repeatYearly && dateYear != null && dateYear != year) return null;

    if (dateCalType == 'solar') {
      try {
        return DateTime(year, dateMonth, dateDay);
      } catch (_) {
        return null;
      }
    } else {
      // Lunar date — convert for this year. If day 30 doesn't exist in month, try day 29.
      var solar = LunarCore.toSolar(dateDay, dateMonth, year, leap: dateLeap);
      if (solar == null && dateDay == 30) {
        solar = LunarCore.toSolar(29, dateMonth, year, leap: false);
      }
      if (solar == null && dateLeap) {
        solar = LunarCore.toSolar(dateDay, dateMonth, year, leap: false);
      }
      return solar;
    }
  }

  Map<String, dynamic> toRow() => {
    'id': id,
    'type': type.key,
    'title': title,
    'personId': personId,
    'dateCalType': dateCalType,
    'dateDay': dateDay,
    'dateMonth': dateMonth,
    'dateYear': dateYear,
    'dateLeap': dateLeap ? 1 : 0,
    'repeatYearly': repeatYearly ? 1 : 0,
    'timeHour': timeHour,
    'timeMinute': timeMinute,
    'location': location,
    'note': note,
    'checklistJson': jsonEncode(checklist),
    'generatedFrom': generatedFrom,
  };

  static FamilyEvent fromRow(Map<String, dynamic> r) {
    List<String> cl = const [];
    final raw = r['checklistJson'];
    if (raw is String && raw.isNotEmpty) {
      try { cl = (jsonDecode(raw) as List).cast<String>(); } catch (_) {}
    }
    return FamilyEvent(
      id: r['id'] as String,
      type: FamilyEventTypeExt.fromKey(r['type'] as String),
      title: r['title'] as String,
      personId: r['personId'] as String?,
      dateCalType: r['dateCalType'] as String,
      dateDay: r['dateDay'] as int,
      dateMonth: r['dateMonth'] as int,
      dateYear: r['dateYear'] as int?,
      dateLeap: (r['dateLeap'] as int? ?? 0) == 1,
      repeatYearly: (r['repeatYearly'] as int? ?? 1) == 1,
      timeHour: r['timeHour'] as int?,
      timeMinute: r['timeMinute'] as int?,
      location: r['location'] as String?,
      note: r['note'] as String?,
      checklist: cl,
      generatedFrom: r['generatedFrom'] as String?,
    );
  }

  FamilyEvent copyWith({
    String? id, FamilyEventType? type, String? title, String? personId,
    String? dateCalType, int? dateDay, int? dateMonth, int? dateYear, bool? dateLeap,
    bool? repeatYearly, int? timeHour, int? timeMinute,
    String? location, String? note, List<String>? checklist, String? generatedFrom,
  }) => FamilyEvent(
    id: id ?? this.id,
    type: type ?? this.type,
    title: title ?? this.title,
    personId: personId ?? this.personId,
    dateCalType: dateCalType ?? this.dateCalType,
    dateDay: dateDay ?? this.dateDay,
    dateMonth: dateMonth ?? this.dateMonth,
    dateYear: dateYear ?? this.dateYear,
    dateLeap: dateLeap ?? this.dateLeap,
    repeatYearly: repeatYearly ?? this.repeatYearly,
    timeHour: timeHour ?? this.timeHour,
    timeMinute: timeMinute ?? this.timeMinute,
    location: location ?? this.location,
    note: note ?? this.note,
    checklist: checklist ?? this.checklist,
    generatedFrom: generatedFrom ?? this.generatedFrom,
  );
}

class LedgerEntry {
  LedgerEntry({
    required this.id,
    required this.eventId,
    required this.personName,
    required this.amount,
    required this.direction,
    this.note,
  });

  final String id;
  final String eventId;
  final String personName;
  final double amount;
  final String direction; // 'given' | 'received'
  final String? note;

  Map<String, dynamic> toRow() => {
    'id': id,
    'eventId': eventId,
    'personName': personName,
    'amount': amount,
    'direction': direction,
    'note': note,
  };

  static LedgerEntry fromRow(Map<String, dynamic> r) => LedgerEntry(
    id: r['id'] as String,
    eventId: r['eventId'] as String,
    personName: r['personName'] as String,
    amount: (r['amount'] as num).toDouble(),
    direction: r['direction'] as String,
    note: r['note'] as String?,
  );
}
