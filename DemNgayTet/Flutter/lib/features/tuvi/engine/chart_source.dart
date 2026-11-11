import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/tuvi_models.dart';
import 'tuvi_engine.dart';

/// Lỗi có thông báo tiếng Việt để hiện thẳng cho người dùng.
class TuViException implements Exception {
  TuViException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Nơi tính lá số (12 cung Tử Vi + Bát Tự) từ thông tin sinh.
///
/// Giao diện chỉ biết lớp trừu tượng này; nguồn tính được chọn ở [ChartSource.instance].
abstract class ChartSource {
  /// ĐIỂM CHỌN DUY NHẤT của nguồn tính lá số: mặc định tính ngay trên máy, không cần mạng.
  static ChartSource instance = LocalChartSource();

  /// Trả về đúng cấu trúc JSON của `/api/chart`; ném [TuViException] khi lỗi.
  /// Khi `b.forecastDate` có giá trị, kết quả kèm `horoscope` (vận hạn tại ngày đó).
  Future<Map<String, dynamic>> compute(BirthInput b);
}

/// Tính trên máy bằng iztro 2.6.5 + lunar-javascript 1.7.7 + lớp ánh xạ `crawler/tuvi_chart_local.js`
/// (trong bundle JS). Đã đối chiếu 37/37 ca với `/api/chart` thật (`crawler/tuvi_chart_verify.py`);
/// riêng `checksum` là mã băm cục bộ vì thuật toán của server không công bố.
class LocalChartSource implements ChartSource {
  @override
  Future<Map<String, dynamic>> compute(BirthInput b) async {
    final value = await TuViEngine.instance.call('makeChart', b.toPayload());
    if (value is! Map) throw TuViException('Bộ tính lá số trả dữ liệu không hợp lệ.');
    final data = value.cast<String, dynamic>();
    validateChart(data);
    return data;
  }
}

/// (Dự phòng, không dùng mặc định) gọi `POST /api/chart` của website gốc. Port từ `callChart` (app.js) và
/// `requestJson` (request-json.js): cùng thời hạn 25 giây và cùng câu báo lỗi.
class RemoteChartSource implements ChartSource {
  RemoteChartSource({http.Client? client}) : _client = client ?? http.Client();

  // Địa chỉ riêng của feature; sẽ bỏ khi có LocalChartSource.
  static const _base = 'https://tuvi-ai-three.vercel.app';
  static const _timeout = Duration(seconds: 25);

  final http.Client _client;

  @override
  Future<Map<String, dynamic>> compute(BirthInput b) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$_base/api/chart'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(b.toPayload()),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw TuViException('Máy chủ phản hồi quá lâu. Hãy thử lại; website chưa tạo kết quả thay thế.');
    } catch (_) {
      throw TuViException('Không kết nối được máy chủ tính lá số. Kiểm tra mạng rồi thử lại.');
    }

    Object? data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw TuViException('Máy chủ chưa trả JSON hợp lệ (HTTP ${res.statusCode}); hãy thử lại sau.');
    }
    if (data is! Map<String, dynamic>) {
      throw TuViException('Máy chủ chưa trả JSON hợp lệ (HTTP ${res.statusCode}); hãy thử lại sau.');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final error = data['error'];
      throw TuViException(error is String && error.isNotEmpty ? error : 'Lỗi HTTP ${res.statusCode}');
    }
    validateChart(data);
    return data;
  }
}

/// Kiểm tra kết quả như `callChart`: đủ 12 cung, 4 trụ, mã đối chiếu và bộ quy tắc.
void validateChart(Map<String, dynamic> data) {
  final palaces = (data['ziwei'] as Map?)?['palaces'];
  final pillars = (data['bazi'] as Map?)?['pillars'];
  final ok = palaces is List &&
      palaces.length == 12 &&
      pillars is Map &&
      pillars.length == 4 &&
      '${data['checksum'] ?? ''}'.isNotEmpty &&
      '${data['ruleset'] ?? ''}'.isNotEmpty;
  if (!ok) throw TuViException('Kết quả tính toán thiếu 12 cung, Bát Tự hoặc mã đối chiếu.');
}
