import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/widget_bridge/calendar_widget_bridge.dart';

enum TaskType { event, todo }
enum TaskPriority { none, low, medium, high }

class CalendarTask {
  CalendarTask({
    required this.id,
    required this.date,
    required this.title,
    this.note,
    this.location,
    this.type = TaskType.todo,
    this.priority = TaskPriority.none,
    this.color,
    required this.createdAt,
    this.calendar = 'work',
  });

  final String id;
  final DateTime date;
  final String title;
  final String? note;
  final String? location;
  final TaskType type;
  final TaskPriority priority;
  final int? color;
  final DateTime createdAt;

  /// Lịch chứa việc này: 'work' | 'family' | 'catholic' | 'buddhist'.
  final String calendar;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'title': title,
    'note': note,
    'location': location,
    'type': type.index,
    'priority': priority.index,
    'color': color,
    'createdAt': createdAt.toIso8601String(),
    'calendar': calendar,
  };

  factory CalendarTask.fromJson(Map<String, dynamic> j) => CalendarTask(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    title: j['title'] as String,
    note: j['note'] as String?,
    location: j['location'] as String?,
    type: TaskType.values[j['type'] as int? ?? 0],
    priority: TaskPriority.values[j['priority'] as int? ?? 0],
    color: j['color'] as int?,
    createdAt: DateTime.parse(j['createdAt'] as String),
    calendar: j['calendar'] as String? ?? 'work',
  );
}

class TaskStore extends ChangeNotifier {
  TaskStore._();
  static final instance = TaskStore._();

  static const _key = 'calendar.tasks';
  final _tasks = <CalendarTask>[];
  bool _loaded = false;

  /// Mọi việc của mọi lịch.
  List<CalendarTask> get all => List.unmodifiable(_tasks);

  List<CalendarTask> tasksIn(String calendar) => _tasks.where((t) => t.calendar == calendar).toList();

  List<CalendarTask> tasksOn(DateTime d, {String calendar = 'work'}) {
    return _tasks
        .where((t) => t.calendar == calendar && t.date.year == d.year && t.date.month == d.month && t.date.day == d.day)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Set<int> taskDayKeys(int year, int month, {String calendar = 'work'}) {
    return _tasks
        .where((t) => t.calendar == calendar && t.date.year == year && t.date.month == month)
        .map((t) => t.date.month * 100 + t.date.day)
        .toSet();
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
        _tasks.addAll(list.map(CalendarTask.fromJson));
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> add(CalendarTask task) async {
    _tasks.add(task);
    notifyListeners();
    await _save();
  }

  Future<void> update(CalendarTask task) async {
    final i = _tasks.indexWhere((t) => t.id == task.id);
    if (i < 0) return;
    _tasks[i] = task;
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    _tasks.removeWhere((t) => t.id == id);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(_tasks.map((t) => t.toJson()).toList()));
    } catch (_) {}
    CalendarWidgetBridge.sync().ignore();
  }
}
