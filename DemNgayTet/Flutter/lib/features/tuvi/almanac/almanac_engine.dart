import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_js/flutter_js.dart';

import 'almanac_source.dart';

/// Lịch ngày tốt chạy TRÊN MÁY: nạp assets/tuvi/almanac_engine.js (lunar-javascript 1.7.7 +
/// lớp ánh xạ crawler/tuvi_almanac_local.js, đối chiếu khớp phản hồi /api/almanac thật)
/// vào flutter_js (JavaScriptCore trên iOS, QuickJS trên Android).
///
/// Nạp lười ở lần tra đầu, giữ một runtime, nhớ kết quả theo ngày trong RAM.
class LocalAlmanacSource implements AlmanacSource {
  LocalAlmanacSource({this.asset = 'assets/tuvi/almanac_engine.js'});

  final String asset;
  JavascriptRuntime? _runtime;
  Future<JavascriptRuntime>? _loading;
  final Map<String, Map<String, dynamic>> _cache = {};

  Future<JavascriptRuntime> _ensure() => _loading ??= () async {
        try {
          final source = await rootBundle.loadString(asset);
          final rt = getJavascriptRuntime(xhr: false);
          final ok = rt.evaluate('$source\n;typeof AlmanacEngine.forDate');
          if (ok.isError || ok.stringResult != 'function') {
            throw AlmanacException('Không nạp được bộ lịch: ${ok.stringResult}');
          }
          return _runtime = rt;
        } catch (e) {
          _loading = null; // cho phép thử lại
          rethrow;
        }
      }();

  Map<String, dynamic> _call(JavascriptRuntime rt, String code) {
    final out = rt.evaluate(code);
    if (out.isError) throw AlmanacException('Bộ lịch gặp lỗi: ${out.stringResult}');
    final data = jsonDecode(out.stringResult);
    if (data is! Map<String, dynamic>) throw const AlmanacException('Bộ lịch trả dữ liệu không hợp lệ.');
    if (data['error'] != null) throw AlmanacException('${data['error']}');
    return data;
  }

  @override
  Future<Map<String, dynamic>> forDate(DateTime d) async {
    final date = isoDate(d);
    final hit = _cache[date];
    if (hit != null) return hit;
    final rt = await _ensure();
    final data = _call(rt, 'AlmanacEngine.forDate(${jsonEncode(date)})');
    if (_cache.length > 400) _cache.clear();
    return _cache[date] = data;
  }

  /// Tứ trụ (can/chi) cho lớp đối chiếu riêng — giờ đồng hồ UTC+7, giờ 0–22.
  Future<Map<String, dynamic>> pillars(int y, int m, int d, int h, int mi) async {
    final rt = await _ensure();
    return _call(rt, 'AlmanacEngine.pillars($y,$m,$d,$h,$mi)');
  }

  void dispose() {
    _runtime?.dispose();
    _runtime = null;
    _loading = null;
  }
}
