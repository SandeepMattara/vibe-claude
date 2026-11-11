import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  );
}

class TaskStore extends ChangeNotifier {
  TaskStore._();
  static final instance = TaskStore._();

  static const _key = 'calendar.tasks';
  static const _widgetChannel = MethodChannel('dem_ngay_tet/widgets');
  final _tasks = <CalendarTask>[];
  bool _loaded = false;

  List<CalendarTask> tasksOn(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return _tasks.where((t) {
      final td = DateTime(t.date.year, t.date.month, t.date.day);
      return td == day;
    }).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Set<int> taskDayKeys(int year, int month) {
    return _tasks
        .where((t) => t.date.year == year && t.date.month == month)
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
    try {
      await _widgetChannel.invokeMethod('refresh');
    } catch (_) {}
  }
}
