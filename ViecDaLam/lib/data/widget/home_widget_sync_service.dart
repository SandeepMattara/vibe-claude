import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:home_widget/home_widget.dart';

import '../../app_config.dart';
import '../../domain/widget_sync.dart';

/// Key trong App Group (UserDefaults suite), khớp ViecWidget.swift.
abstract final class WidgetKeys {
  static const payload = 'payload';
  static const pendingTaps = 'pendingTaps';
}

/// Nguồn sự thật duy nhất cho widget: đọc DB -> dựng payload -> ghi App Group
/// -> yêu cầu iOS vẽ lại đúng widget kind.
///
/// Gom các lần gọi sát nhau (debounce 300 ms); mọi lời gọi trong cùng đợt nhận
/// chung một Future, hoàn thành khi lần ghi cuối đã chạy xong.
/// Nền tảng khác iOS: không làm gì.
class HomeWidgetSyncService implements WidgetSyncService {
  HomeWidgetSyncService(
    this._loadPayload, {
    this.debounce = const Duration(milliseconds: 300),
  });

  final Future<Map<String, Object?>> Function() _loadPayload;
  final Duration debounce;

  Timer? _timer;
  Completer<void>? _pending;

  @override
  Future<void> sync() {
    if (kIsWeb || !Platform.isIOS) return Future.value();
    final c = _pending ??= Completer<void>();
    _timer?.cancel();
    _timer = Timer(debounce, _flush);
    return c.future;
  }

  Future<void> _flush() async {
    final c = _pending;
    _pending = null;
    if (c == null) return;
    try {
      final payload = await _loadPayload();
      await HomeWidget.saveWidgetData<String>(
        WidgetKeys.payload,
        jsonEncode(payload),
      );
      await HomeWidget.updateWidget(iOSName: kWidgetKind);
      c.complete();
    } catch (e, st) {
      // Lần mở app / resume sau sẽ sync lại.
      dev.log('Widget sync lỗi', error: e, stackTrace: st, name: 'sync');
      c.completeError(e, st);
    }
  }
}
