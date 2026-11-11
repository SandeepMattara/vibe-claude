import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_js/flutter_js.dart';

import '../data/tuvi_models.dart';
import 'chart_source.dart';

/// Bộ luận giải GỐC của website chạy trong `flutter_js` (JavaScriptCore trên iOS).
///
/// `assets/tuvi/engine/tuvi_engine.js` do `crawler/tuvi_bundle.py` ghép từ các module ES
/// của web (không port tay). Mọi hàm nhận JSON, trả JSON qua `TuviEngine.call(name, json)`.
class TuViEngine {
  TuViEngine._();

  static final TuViEngine instance = TuViEngine._();
  static const _asset = 'assets/tuvi/engine/tuvi_engine.js';

  JavascriptRuntime? _runtime;
  Future<void>? _loading;
  final Map<String, Object?> _cache = {};

  /// Nạp bundle một lần. Gọi sau khung hình đầu để không chặn lúc mở tab.
  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final source = await rootBundle.loadString(_asset);
      // Không cần fetch/XHR: bộ luận là hàm thuần.
      final runtime = getJavascriptRuntime(xhr: false);
      final done = runtime.evaluate('$source\n;typeof TuviEngine.call');
      if (done.isError || done.stringResult != 'function') {
        throw TuViException('Không nạp được bộ luận giải: ${done.stringResult}');
      }
      _runtime = runtime;
    } catch (e) {
      _loading = null; // cho phép thử lại ở lần gọi sau
      if (e is TuViException) rethrow;
      throw TuViException('Không nạp được bộ luận giải: $e');
    }
  }

  /// Gọi một hàm của bundle. [cacheKey] khác null thì kết quả được giữ lại theo khoá.
  Future<Object?> call(String name, Json args, {String? cacheKey}) async {
    if (cacheKey != null && _cache.containsKey(cacheKey)) return _cache[cacheKey];
    await ensureLoaded();
    // Nhường một nhịp để vòng xoay "đang luận" kịp vẽ trước khi JS chạy đồng bộ.
    await Future<void>.delayed(Duration.zero);
    // jsonEncode hai lần: lần ngoài biến chuỗi JSON thành một hằng chuỗi JS hợp lệ.
    final code = 'TuviEngine.call(${jsonEncode(name)}, ${jsonEncode(jsonEncode(args))})';
    final out = _runtime!.evaluate(code);
    if (out.isError) throw TuViException('Bộ luận giải gặp lỗi: ${out.stringResult}');
    final Object? decoded;
    try {
      decoded = jsonDecode(out.stringResult);
    } catch (_) {
      throw TuViException('Bộ luận giải trả dữ liệu không đọc được.');
    }
    if (decoded is! Map || decoded['ok'] != true) {
      throw TuViException('${decoded is Map ? decoded['error'] : 'Bộ luận giải gặp lỗi.'}');
    }
    final value = decoded['value'];
    if (cacheKey != null) {
      // Giữ bộ nhớ đệm gọn: bài luận của vài lá số gần nhất là đủ.
      if (_cache.length > 160) _cache.remove(_cache.keys.first);
      _cache[cacheKey] = value;
    }
    return value;
  }

  void clearCache() => _cache.clear();

  static String _sum(Json result) => '${result['checksum']}';

  /// Bài luận một chủ đề (`renderAutoReading` + `makeRuleReading`).
  /// [selected]: tên cung (chủ đề `allpalaces`) hoặc mã mục Bát Tự (chủ đề `bazi`).
  Future<Json> reading(Json result, String topic, {String? selected, int? referenceYear}) async {
    final value = await call(
      'reading',
      {'result': result, 'topic': topic, 'selected': selected, 'referenceYear': referenceYear},
      cacheKey: 'reading|${_sum(result)}|$topic|${selected ?? ''}|${referenceYear ?? ''}',
    );
    return (value as Map).cast<String, dynamic>();
  }

  /// Báo cáo kỳ vận từ `horoscope` của `/api/chart` (`makeForecastReport`).
  Future<Json> forecast(Json result, Json details, String topic, String date) async {
    final value = await call(
      'forecast',
      {'result': result, 'details': details, 'topic': topic, 'date': date},
      cacheKey: 'forecast|${_sum(result)}|$topic|$date',
    );
    return (value as Map).cast<String, dynamic>();
  }

  /// Căn cứ cung Phu Thê theo quy tắc (`spouseVisualContext`).
  Future<Json> spouseContext(Json result) async {
    final value = await call('spouse', {'result': result}, cacheKey: 'spouse|${_sum(result)}');
    return ((value as Map)['context'] as Map).cast<String, dynamic>();
  }

  /// Rút gọn lá số về dạng dùng để so hai người (`confirmedChart`).
  Future<Json> confirmedChart(Json result) async =>
      ((await call('confirmedChart', {'result': result})) as Map).cast<String, dynamic>();

  /// Bài đọc kết hợp hai lá số (`makeRelationshipReading`). Trả `{report, text, label}`.
  Future<Json> relationship(Json a, Json b, String relationship) async =>
      ((await call('relationship', {'a': a, 'b': b, 'relationship': relationship})) as Map).cast<String, dynamic>();

  /// Hằng số của web: nhãn chủ đề, quan hệ, bộ quy tắc…
  Future<Json> meta() async => ((await call('meta', const {}, cacheKey: 'meta')) as Map).cast<String, dynamic>();

  /// Toàn bộ luận giải dạng TXT (`reportText` của app.js). Trả `{text, fileStem}`.
  Future<Json> reportText(Json result, {Json? forecastInfo, Map<String, String>? autoReadings, int? referenceYear}) async =>
      ((await call('reportText', {
        'result': result,
        'forecastInfo': forecastInfo,
        'autoReadings': autoReadings,
        'referenceYear': referenceYear,
      })) as Map)
          .cast<String, dynamic>();

  /// Dữ liệu lá số + luận giải dạng JSON (`exportData`). Trả `{json, fileStem}`.
  Future<Json> exportJson(Json result, {Json? forecastInfo, Map<String, String>? autoReadings, int? referenceYear}) async =>
      ((await call('exportJson', {
        'result': result,
        'forecastInfo': forecastInfo,
        'autoReadings': autoReadings,
        'referenceYear': referenceYear,
      })) as Map)
          .cast<String, dynamic>();
}
