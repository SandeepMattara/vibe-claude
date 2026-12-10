import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:home_widget/home_widget.dart';

import '../repositories/task_repository.dart';
import 'home_widget_sync_service.dart';

/// Một lần bấm "+" trên widget, widget ghi tạm vào App Group.
class WidgetTap {
  const WidgetTap({required this.id, required this.taskId, required this.at});

  final String id;
  final String taskId;
  final DateTime at;

  static WidgetTap? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], taskId = raw['taskId'], at = raw['at'];
    if (id is! String || taskId is! String || at is! String) return null;
    final time = DateTime.tryParse(at);
    if (time == null) return null;
    return WidgetTap(id: id, taskId: taskId, at: time);
  }
}

/// Widget không ghi thẳng vào DB (DB nằm trong sandbox của app); nó xếp hàng
/// các lần bấm, app nạp vào DB khi mở / quay lại. Mỗi lần bấm có id riêng
/// nên nạp lại nhiều lần cũng không nhân đôi.
class WidgetTapInbox {
  WidgetTapInbox(this._repo);
  final TaskRepository _repo;

  /// Trả về số lần ghi mới được nạp.
  Future<int> drain() async {
    if (kIsWeb || !Platform.isIOS) return 0;
    try {
      final taps = await _read();
      if (taps.isEmpty) return 0;
      final added = await _repo.importWidgetTaps(taps);
      await _remove({for (final t in taps) t.id});
      return added;
    } catch (e, st) {
      dev.log('Nạp lần bấm từ widget lỗi', error: e, stackTrace: st);
      return 0;
    }
  }

  Future<List<Map<String, Object?>>> _readRaw() async {
    final raw = await HomeWidget.getWidgetData<String>(WidgetKeys.pendingTaps);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return [
      for (final e in decoded)
        if (e is Map) e.cast<String, Object?>(),
    ];
  }

  Future<List<WidgetTap>> _read() async => [
    for (final e in await _readRaw()) ?WidgetTap.tryParse(e),
  ];

  /// Đọc lại rồi chỉ xóa các id đã xử lý, giữ lần bấm mới chen vào giữa chừng.
  Future<void> _remove(Set<String> ids) async {
    final left = (await _readRaw()).where((e) => !ids.contains(e['id']));
    await HomeWidget.saveWidgetData<String>(
      WidgetKeys.pendingTaps,
      left.isEmpty ? null : jsonEncode(left.toList()),
    );
  }
}
