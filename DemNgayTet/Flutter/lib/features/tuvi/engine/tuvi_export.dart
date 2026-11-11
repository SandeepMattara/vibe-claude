import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/tuvi_session.dart';
import 'chart_source.dart';
import 'tuvi_engine.dart';

/// Tải kết quả về máy như web (PNG / TXT / JSON), trên app thì mở bảng Chia sẻ của hệ điều hành.
/// Tên tệp giữ đúng `fileStem` của app.js.
abstract final class TuViExport {
  static Future<void> _shareFile(String name, List<int> bytes, String mime, {Rect? origin}) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: mime)], sharePositionOrigin: origin));
  }

  static Rect? originOf(BuildContext context) {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  static Map<String, dynamic> _require() {
    final r = TuViSession.instance.result;
    if (r == null) throw TuViException('Hãy lập lá số trước.');
    return r;
  }

  /// Toàn bộ luận giải TXT (`reportText`).
  static Future<void> shareText(BuildContext context) async {
    final origin = originOf(context);
    final s = TuViSession.instance, r = _require();
    final out = await TuViEngine.instance.reportText(r,
        forecastInfo: s.forecast?['report'] as Map<String, dynamic>?, autoReadings: s.autoReadings, referenceYear: s.forecastYear);
    // BOM như web để Notepad trên Windows đọc đúng tiếng Việt.
    await _shareFile('${out['fileStem']}-luan-giai.txt', [0xEF, 0xBB, 0xBF, ...utf8.encode('${out['text']}')],
        'text/plain', origin: origin);
  }

  /// Dữ liệu đối chiếu JSON (`exportData`).
  static Future<void> shareJson(BuildContext context) async {
    final origin = originOf(context);
    final s = TuViSession.instance, r = _require();
    final out = await TuViEngine.instance.exportJson(r,
        forecastInfo: s.forecast?['report'] as Map<String, dynamic>?, autoReadings: s.autoReadings, referenceYear: s.forecastYear);
    await _shareFile('${out['fileStem']}.json', utf8.encode('${out['json']}'), 'application/json', origin: origin);
  }

  /// Ảnh lá số 12 cung từ một [RepaintBoundary].
  static Future<void> sharePng(BuildContext context, GlobalKey boundaryKey) async {
    final origin = originOf(context);
    final r = _require();
    final boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) throw TuViException('Chưa vẽ xong lá số để xuất ảnh.');
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw TuViException('Không tạo được ảnh lá số.');
    final b = (r['birth'] as Map?) ?? const {};
    final stem = 'tuvi-${b['year'] != null ? b['solarDate'] : 'la-so'}-${r['checksum']}';
    await _shareFile('$stem-12-cung.png', data.buffer.asUint8List(), 'image/png', origin: origin);
  }

}
