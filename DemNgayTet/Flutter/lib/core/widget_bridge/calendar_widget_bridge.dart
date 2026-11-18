import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../calendar/sources/family_source.dart';
import '../calendar/sources/catholic_source.dart';
import '../calendar/sources/buddhist_source.dart';

/// Serialises events from each non-work source into the SharedPreferences keys
/// that AppDelegate.WidgetBridge.sync() copies to the App Group for WidgetKit.
class CalendarWidgetBridge {
  static const _channel = MethodChannel('dem_ngay_tet/widgets');

  static const _familyKey = 'flutter.calendar.family_events';
  static const _catholicKey = 'flutter.calendar.catholic_events';
  static const _buddhistKey = 'flutter.calendar.buddhist_events';

  /// Call this on app launch and whenever a calendar source changes.
  static Future<void> sync() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();

    await Future.wait([
      _syncFamily(prefs, now),
      _syncCatholic(prefs, now),
      _syncBuddhist(prefs, now),
    ]);

    try {
      await _channel.invokeMethod('refresh');
    } catch (_) {
      // Widget channel not available on Android or simulator — ignore.
    }
  }

  static Future<void> _syncFamily(SharedPreferences prefs, DateTime now) async {
    final source = FamilySource();
    final events = await source.eventsForMonth(now.year, now.month);
    final json = events.map((e) => {
      'day': '${e.date.year}${e.date.month.toString().padLeft(2, '0')}${e.date.day.toString().padLeft(2, '0')}',
      'title': e.title,
      'color': '0xFF${(0xFFE65100).toRadixString(16).substring(2).toUpperCase()}',
    }).toList();
    await prefs.setString(_familyKey, jsonEncode(json));
  }

  static Future<void> _syncCatholic(SharedPreferences prefs, DateTime now) async {
    final source = CatholicSource();
    final events = await source.eventsForMonth(now.year, now.month);
    final json = events.map((e) => {
      'day': '${e.date.year}${e.date.month.toString().padLeft(2, '0')}${e.date.day.toString().padLeft(2, '0')}',
      'title': e.title,
      'color': '0xFFFF6D00',
    }).toList();
    await prefs.setString(_catholicKey, jsonEncode(json));
  }

  static Future<void> _syncBuddhist(SharedPreferences prefs, DateTime now) async {
    final source = BuddhistSource();
    final events = await source.eventsForMonth(now.year, now.month);
    final json = events.map((e) => {
      'day': '${e.date.year}${e.date.month.toString().padLeft(2, '0')}${e.date.day.toString().padLeft(2, '0')}',
      'title': e.title,
      'color': '0xFFF57F17',
    }).toList();
    await prefs.setString(_buddhistKey, jsonEncode(json));
  }
}
