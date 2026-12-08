import 'package:flutter/material.dart';

import 'models.dart';
import 'store.dart';
import 'sync.dart';

/// Snackbar dùng chung cho toàn app.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void toast(String msg) => messengerKey.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg)));

/// Tự ghi mọi thay đổi lên sheet ngay khi người dùng sửa trên app.
/// Lỗi mạng → giữ lại (dòng "chưa sync" / xoá chờ), lần mở app sau tự đẩy tiếp.
class AutoSync {
  static final busy = ValueNotifier<bool>(false);
  static Future<void> _chain = Future.value();

  /// Chạy tuần tự, tránh 2 lần ghi chồng nhau.
  static Future<T> _queue<T>(Future<T> Function() job) {
    final next = _chain.then((_) async {
      busy.value = true;
      try {
        return await job();
      } finally {
        busy.value = false;
      }
    });
    _chain = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Đẩy các xoá đang chờ + dòng mới/đã sửa. Trả về số thao tác đã ghi.
  static Future<int> flush(Store store) => _queue(() async {
        final sync = SheetSync(store);
        var n = 0;
        for (final p in [...store.pendingDeletes]) {
          final room = rooms.firstWhere((r) => r.id == p.$1);
          await sync.clearRow(room, p.$2);
          await store.doneDelete(p);
          n++;
        }
        n += await sync.push();
        return n;
      });

  /// Gọi sau mỗi thay đổi trên app.
  static Future<void> push(Store store, {String done = 'Đã lưu lên sheet ✓'}) async {
    if (store.scriptUrl.isEmpty) return;
    try {
      final n = await flush(store);
      if (n > 0) toast(done);
    } catch (_) {
      toast('Chưa lưu lên sheet được (mất mạng?) · sẽ tự thử lại khi mở app');
    }
  }
}
