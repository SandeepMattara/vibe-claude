import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hros_app_commonwidgets/common/Models/UserLogin.dart';
import 'package:hros_app_commonwidgets/login_widget/models/phone_otp_tenant_option.dart';
import 'package:http/http.dart' as http;

import 'models/app_notification_model.dart';

/// Host dùng chung cho cả 2 tenant (tenant phân biệt bằng field `tenant` lúc
/// login + JWT). Đổi bằng --dart-define=DUAL_HOST=api.blazeup.ai.
const String kDualHost =
    String.fromEnvironment('DUAL_HOST', defaultValue: 'api.blazeup.ai');

class DualApiException implements Exception {
  final String message;
  DualApiException(this.message);
  @override
  String toString() => message;
}

/// 1 phiên đăng nhập độc lập cho 1 tenant — KHÔNG đụng GlobalData của app
/// chính, mỗi session tự giữ token + tự refresh.
class TenantSession {
  final int slot;
  final String platform;
  String tenantName = '';
  String email = '';
  String _password = '';
  bool _rememberPassword = true;
  String _tenantId = '';
  UserLoginResponse userLogin = UserLoginResponse();

  TenantSession(this.slot, this.platform);

  bool get isLoggedIn => (userLogin.dataToken?.accessToken ?? '').isNotEmpty;

  String get displayName =>
      tenantName.isNotEmpty ? tenantName : 'Tenant ${slot + 1}';

  static const _storage = FlutterSecureStorage();
  String get _storageKey => 'dual_session_$slot';

  Uri _uri(String path, [Map<String, dynamic>? query]) =>
      Uri.https(kDualHost, path, query);

  Map<String, String> _headers({bool auth = true}) => {
        'Content-Type': 'application/json; charset=UTF-8',
        'x-platform': platform,
        if (auth)
          'authorization': 'Bearer ${userLogin.dataToken?.accessToken ?? ''}',
      };

  static dynamic _decode(http.Response res) {
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    String msg = 'HTTP ${res.statusCode}';
    try {
      final data = body?['data'];
      if (data is List && data.isNotEmpty) {
        msg = data.first['defaultMessage']?.toString() ?? msg;
      } else if (body?['message'] != null) {
        msg = body['message'].toString();
      }
    } catch (_) {}
    throw DualApiException(msg);
  }

  // ---------------- Login ----------------

  static const _timeout = Duration(seconds: 20);

  /// Giống common-widgets fetchTenantsForEmail: chỉ gửi email → danh sách
  /// tenant (tenantId/tenantName/domain/verificationKey).
  Future<List<PhoneOtpTenantOption>> fetchTenants(String email) async {
    final res = await http
        .post(_uri('/auth-api/sign-in/credentials'),
            headers: _headers(auth: false), body: jsonEncode({'email': email}))
        .timeout(_timeout,
            onTimeout: () =>
                throw DualApiException('Hết thời gian chờ server'));
    final json = _decode(res);
    final data = json is Map ? json['data'] : null;
    if (data is! Map) return [];
    return PhoneOtpTenantOption.listFromVerifyData(
        Map<String, dynamic>.from(data));
  }

  /// POST sign-in/credentials (prod bắt buộc email + password).
  /// Trả về danh sách tenant nếu BE yêu cầu chọn workspace, null nếu đã
  /// đăng nhập xong.
  Future<List<PhoneOtpTenantOption>?> login({
    required String email,
    required String password,
    PhoneOtpTenantOption? tenant,
    String? label,
    bool remember = true,
  }) async {
    final params = <String, dynamic>{
      'rememberMe': true,
      'email': email,
      'password': password,
      if (tenant != null) 'tenant': tenant.id,
      if ((tenant?.verificationKey ?? '').isNotEmpty)
        'verificationKey': tenant!.verificationKey,
    };
    final res = await http
        .post(_uri('/auth-api/sign-in/credentials'),
            headers: _headers(auth: false), body: jsonEncode(params))
        .timeout(_timeout,
            onTimeout: () =>
                throw DualApiException('Hết thời gian chờ server'));
    final json = _decode(res);
    final data = json?['data'];
    if (data is! Map) throw DualApiException('Response login không hợp lệ');
    final map = Map<String, dynamic>.from(data);
    if ((map['accessToken'] ?? '').toString().isEmpty) {
      final tenants = PhoneOtpTenantOption.listFromVerifyData(map);
      if (tenants.isNotEmpty) return tenants;
    }
    if (map['requiredTwoFactor'] != null) {
      throw DualApiException('Tài khoản bật 2FA — app này chưa hỗ trợ');
    }
    if (map['isFirstLogin'] == true) {
      throw DualApiException(
          'Lần đăng nhập đầu — đổi mật khẩu trên app BlazeUp trước');
    }
    final login = UserLoginResponse.fromJson(Map<String, dynamic>.from(json));
    if ((login.dataToken?.accessToken ?? '').isEmpty) {
      throw DualApiException('Không nhận được token');
    }
    if ((login.dataToken?.tenant ?? '').isEmpty && tenant != null) {
      login.dataToken?.tenant = tenant.id;
    }
    // Giữ nguyên object userLogin (messaging-lib đang giữ reference).
    userLogin.dataToken = login.dataToken;
    final l = (label ?? '').trim();
    tenantName = l.isNotEmpty ? l : (tenant?.name ?? tenantName);
    this.email = email;
    // Không nhớ mật khẩu → chỉ giữ trong RAM (mở lại app phải nhập lại).
    _password = password;
    _rememberPassword = remember;
    _tenantId = login.dataToken?.tenant ?? tenant?.id ?? '';
    await loadUserInfo();
    await _save();
    return null;
  }

  /// `current-user` → userLogin.data (employee id… messaging-lib cần).
  Future<void> loadUserInfo() async {
    final json = await _authed(
        (h) => http.get(_uri('/auth-api/current-user'), headers: h));
    final data = json?['data'];
    if (data is Map) {
      userLogin.data =
          UserInfoDataResponse.fromJson(Map<String, dynamic>.from(data));
    }
  }

  String get tenantId => _tenantId;

  String get savedPassword => _password;

  bool get hasSavedCredentials => email.isNotEmpty && _password.isNotEmpty;

  /// Login lại bằng email/password đã lưu; BE bắt chọn tenant thì tự chọn
  /// đúng tenant đã lưu.
  Future<void> quickLogin() async {
    if (!hasSavedCredentials) {
      throw DualApiException('Chưa lưu mật khẩu cho $displayName');
    }
    final tenants = await login(email: email, password: _password);
    if (tenants == null) return;
    final tenant = tenants.where((t) => t.id == _tenantId).firstOrNull;
    if (tenant == null) {
      throw DualApiException('Không tìm thấy tenant đã lưu cho $displayName');
    }
    await login(email: email, password: _password, tenant: tenant);
  }

  /// Gọi API kèm token; gặp 401 (token hết hạn) thì tự login lại bằng
  /// email/password đã lưu rồi gọi lại 1 lần — không dùng refresh token.
  Future<dynamic> _authed(
      Future<http.Response> Function(Map<String, String> headers) call) async {
    var res = await call(_headers()).timeout(_timeout);
    if (res.statusCode == 401) {
      await quickLogin();
      res = await call(_headers());
    }
    return _decode(res);
  }

  // ---------------- Notification ----------------

  Future<AppNotificationListResponse> getNotifications(
      {String? cursor, int limit = 20}) async {
    final query = <String, dynamic>{
      'limit': '$limit',
      if ((cursor ?? '').isNotEmpty) 'cursor': cursor,
    };
    final json = await _authed((h) =>
        http.get(_uri('/notification-api/notifications', query), headers: h));
    return AppNotificationListResponse.fromJson(json);
  }

  Future<void> markRead(List<String> ids) async {
    await _authed((h) => http.post(_uri('/notification-api/notifications/read'),
        headers: h, body: jsonEncode(markReadBody(ids: ids))));
  }

  // ---------------- Ticket ----------------

  /// Chi tiết ticket (kèm `comments`). [id] là `_id` hoặc ticketNumber.
  /// [scope] desk|support|msp — BE bắt buộc.
  Future<Map<String, dynamic>> getTicket(String id, String scope) async {
    final isObjectId = RegExp(r'^[a-f0-9]{24}$').hasMatch(id);
    final json = await _authed((h) => http.get(
        _uri('/tickets-api/ticket', {
          'page': '1',
          'limit': '1',
          if (isObjectId) 'ids': id else 'ticketNumber': id,
          'scope': scope,
        }),
        headers: h));
    final data = json?['data'];
    if (data is! List || data.isEmpty) {
      throw DualApiException('Không tìm thấy ticket hoặc không có quyền xem');
    }
    return Map<String, dynamic>.from(data.first);
  }

  /// Activity (audit trail) của ticket, mới nhất trước.
  Future<List<Map<String, dynamic>>> getTicketHistory(String ticketId) async {
    final json = await _authed((h) => http.get(
        _uri('/tickets-api/audit-trail/tickets', {
          'filterValue': ticketId,
          'filterField': 'documentId',
          'page': '1',
          'limit': '100',
          'sort': 'createdAt:desc',
        }),
        headers: h));
    final data = json?['data'];
    if (data is! List) return [];
    return data.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }

  final _presignedCache = <String, String>{};

  /// URL xem file đính kèm (Doc Central) — mint mới mỗi lần mở màn, URL hết
  /// hạn sau 5 phút nên chỉ cache trong phiên xem.
  Future<String?> presignedUrl(String provider, String key) async {
    final cacheKey = '$provider/$key';
    if (_presignedCache.containsKey(cacheKey)) return _presignedCache[cacheKey];
    try {
      final json = await _authed((h) => http.get(
          _uri('/dc-api/storage/presigned-url',
              {'provider': provider, 'key': key, 'expiresIn': '300'}),
          headers: h));
      final data = json?['data'] ?? json;
      final url = data is Map ? data['url']?.toString() : null;
      if (url != null) _presignedCache[cacheKey] = url;
      return url;
    } catch (_) {
      return null;
    }
  }

  void clearPresignedCache() => _presignedCache.clear();

  /// Thêm comment. [noteType]: REGULAR (requester thấy) | INTERNAL.
  Future<void> addComment(String ticketId, String scope, String message,
      {String noteType = 'REGULAR'}) async {
    await _authed((h) => http.patch(
        _uri('/tickets-api/ticket', {'ids': ticketId, 'scope': scope}),
        headers: h,
        body: jsonEncode({
          'comments': [
            {'message': message, 'noteType': noteType}
          ]
        })));
  }

  // ---------------- Persist ----------------

  Future<void> _save() async {
    await _storage.write(
        key: _storageKey,
        value: jsonEncode({
          'tenantName': tenantName,
          'email': email,
          'password': _rememberPassword ? _password : '',
          'tenantId': _tenantId,
          'token': userLogin.dataToken?.toJson(),
        }));
  }

  /// Khôi phục phiên đã lưu: token còn dùng được thì vào luôn, không thì tự
  /// login lại bằng mật khẩu đã lưu. Lỗi thì giữ email/pass để bấm login lại.
  Future<void> restore() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      tenantName = map['tenantName'] ?? '';
      email = map['email'] ?? '';
      _password = map['password'] ?? '';
      _rememberPassword = _password.isNotEmpty;
      _tenantId = map['tenantId'] ?? '';
      if (map['token'] is Map) {
        userLogin.dataToken =
            DataToken.fromJson(Map<String, dynamic>.from(map['token']));
      }
      if (isLoggedIn) {
        await loadUserInfo();
      } else if (map['token'] is Map) {
        await quickLogin();
      }
    } catch (_) {
      userLogin.dataToken = null;
      userLogin.data = null;
    }
  }

  /// Thoát tenant này: xoá token nhưng giữ email/pass (nếu nhớ mật khẩu) để
  /// lần sau ô login điền sẵn.
  Future<void> logout() async {
    userLogin.dataToken = null;
    userLogin.data = null;
    if (!_rememberPassword) _password = '';
    await _save();
  }
}
