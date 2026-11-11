import 'dart:convert';

import 'package:http/http.dart' as http;

import 'almanac_engine.dart';

/// Nguồn dữ liệu một trang lịch: JSON đúng cấu trúc `GET /api/almanac?date=` của
/// tuvi-ai-three.vercel.app (`{ruleset, day, days}`).
abstract class AlmanacSource {
  Future<Map<String, dynamic>> forDate(DateTime d);

  /// CHỖ DUY NHẤT chọn nguồn. Mặc định chạy trên máy (offline, không gọi mạng).
  static final AlmanacSource instance = LocalAlmanacSource();
}

/// Lỗi có câu chữ hiển thị được, giống thông báo của web.
class AlmanacException implements Exception {
  const AlmanacException(this.message);
  final String message;
  @override
  String toString() => message;
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Gọi thẳng server gốc — CHỈ để đối chiếu/kiểm thử, không được chọn ở [AlmanacSource.instance].
class RemoteAlmanacSource implements AlmanacSource {
  RemoteAlmanacSource({http.Client? client}) : _client = client ?? http.Client();

  static const _base = 'https://tuvi-ai-three.vercel.app';
  final http.Client _client;

  @override
  Future<Map<String, dynamic>> forDate(DateTime d) async {
    final date = isoDate(d);
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$_base/api/almanac?date=${Uri.encodeQueryComponent(date)}'))
          .timeout(const Duration(seconds: 25));
    } on Exception {
      throw const AlmanacException('Máy chủ phản hồi quá lâu. Hãy thử lại; website chưa tạo kết quả thay thế.');
    }
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw AlmanacException('Máy chủ chưa trả JSON hợp lệ (HTTP ${res.statusCode}); hãy thử lại sau.');
    }
    if (data is! Map<String, dynamic>) throw AlmanacException('Lỗi HTTP ${res.statusCode}');
    if (res.statusCode >= 400) throw AlmanacException('${data['error'] ?? 'Lỗi HTTP ${res.statusCode}'}');
    return data;
  }
}
