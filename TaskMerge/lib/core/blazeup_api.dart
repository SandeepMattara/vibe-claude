import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import 'http_util.dart';
import 'store.dart';

/// Đổi bằng --dart-define=BLAZEUP_HOST=... (mặc định production như app).
const String kBlazeupHost = String.fromEnvironment(
  'BLAZEUP_HOST',
  defaultValue: 'api.blazeup.ai',
);

class TenantOption {
  TenantOption(this.id, this.name, this.verificationKey);
  final String id;
  final String name;
  final String? verificationKey;

  static List<TenantOption> listFrom(Map<String, dynamic> data) {
    final raw =
        data['tenants'] ??
        data['tenantList'] ??
        data['availableTenants'] ??
        data['companies'];
    if (raw is! List) return [];
    final out = <TenantOption>[];
    for (final e in raw.whereType<Map>()) {
      final id = str(e['id'] ?? e['_id'] ?? e['tenantId'] ?? e['tenant_id']);
      final name = str(
        e['name'] ??
            e['companyName'] ??
            e['company_name'] ??
            e['title'] ??
            e['tenantName'],
      );
      if (id == null || name == null) continue;
      out.add(TenantOption(id, name, str(e['verificationKey'])));
    }
    return out;
  }
}

class Taxonomy {
  Taxonomy(
    this.id,
    this.name, {
    this.isDefault = false,
    this.order,
    this.status,
    this.milestones = const [],
  });
  final String id;
  final String name;
  final bool isDefault;
  final int? order;
  final String? status;

  /// Chỉ có ở project: milestone của project đó.
  final List<Taxonomy> milestones;

  static Taxonomy? fromJson(Map<String, dynamic> j) {
    final id = str(j['_id'] ?? j['id']);
    final name = str(j['name'] ?? j['projectName']);
    if (id == null || name == null) return null;
    final o = j['order'];
    final ms = j['milestones'];
    return Taxonomy(
      id,
      name,
      isDefault: j['isDefault'] == true,
      order: o is num ? o.toInt() : null,
      status: str(j['status']),
      milestones: ms is List
          ? ms
                .whereType<Map>()
                .map((e) => Taxonomy.fromJson(Map<String, dynamic>.from(e)))
                .whereType<Taxonomy>()
                .toList()
          : const [],
    );
  }
}

class Person {
  Person(this.id, this.name, {this.email});
  final String id;
  final String name;
  final String? email;
}

class CreatedTask {
  CreatedTask(this.objectId, this.taskNumber);
  final String objectId;

  /// Mã hiển thị, vd. BLAZ11-73.
  final String taskNumber;
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.taskNumber,
    required this.title,
    required this.statusId,
    required this.statusName,
    this.statusColor,
    this.statusBg,
    this.projectId,
    this.projectName,
    this.priorityName,
    this.assigneeId,
    this.assigneeName,
    this.createdAt,
    this.milestones,
  });
  final String id;
  final String taskNumber;
  final String title;
  String statusId;
  String statusName;
  String? statusColor;
  String? statusBg;
  final String? projectId;
  final String? projectName;
  final String? priorityName;
  final String? assigneeId;
  final String? assigneeName;
  final DateTime? createdAt;

  /// Milestone đang gắn (id → tên); null khi BlazeUp không trả trường này.
  Map<String, String?>? milestones;

  bool get isCompleted {
    final s = statusName.trim().toLowerCase();
    return s == 'completed' || s == 'complete';
  }
}

/// Kết quả lấy task: [total] là số BlazeUp báo, có thể lớn hơn số đã tải.
class TaskPage {
  TaskPage(this.items, this.total);
  final List<TaskItem> items;
  final int total;
}

/// Phiên BlazeUp: đăng nhập email/mật khẩu (giống app), lưu cả mật khẩu để
/// token hết hạn (401) thì tự đăng nhập lại.
class BlazeupApi {
  static const _key = 'blazeup_session';

  String email = '';
  String _password = '';
  String tenantId = '';
  String tenantName = '';
  String accessToken = '';
  Person? me;

  bool get isLoggedIn => accessToken.isNotEmpty;
  bool get hasSavedCredentials => email.isNotEmpty && _password.isNotEmpty;

  String get _platform =>
      Platform.isIOS || Platform.isMacOS ? 'IOS' : 'ANDROID';

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.https(kBlazeupHost, path, q);

  Map<String, String> _headers({bool auth = true}) => {
    'Content-Type': 'application/json; charset=UTF-8',
    'x-platform': _platform,
    if (auth) 'authorization': 'Bearer $accessToken',
  };

  // ---------------- Đăng nhập ----------------

  /// Trả danh sách workspace nếu BE bắt chọn, null khi đã vào xong.
  Future<List<TenantOption>?> login({
    required String email,
    required String password,
    TenantOption? tenant,
  }) async {
    final res = await http
        .post(
          _uri('/auth-api/sign-in/credentials'),
          headers: _headers(auth: false),
          body: jsonEncode({
            'rememberMe': true,
            'email': email.trim(),
            'password': password,
            if (tenant != null) 'tenant': tenant.id,
            if ((tenant?.verificationKey ?? '').isNotEmpty)
              'verificationKey': tenant!.verificationKey,
          }),
        )
        .timeout(requestTimeout);
    debugPrint('[login] HTTP ${res.statusCode}');
    final json = decodeOrThrow(res, service: 'Đăng nhập');
    final data = json is Map ? json['data'] : null;
    if (data is! Map) throw ApiException('Phản hồi đăng nhập không hợp lệ');
    final map = Map<String, dynamic>.from(data);
    final token = str(map['accessToken']);
    if (token == null) {
      final tenants = TenantOption.listFrom(map);
      if (tenants.isNotEmpty) return tenants;
      if (map['requiredTwoFactor'] != null) {
        throw ApiException('Tài khoản bật 2FA — app này chưa hỗ trợ');
      }
      if (map['isFirstLogin'] == true) {
        throw ApiException(
          'Lần đăng nhập đầu: đổi mật khẩu trên app BlazeUp trước',
        );
      }
      throw ApiException('Không nhận được token');
    }
    accessToken = token;
    this.email = email.trim();
    _password = password;
    tenantId = str(map['tenant']) ?? tenant?.id ?? tenantId;
    if (tenant != null) tenantName = tenant.name;
    await loadMe();
    await _save();
    return null;
  }

  /// Đăng nhập lại bằng email/mật khẩu đã lưu; tự chọn đúng workspace cũ.
  /// Bước 1 (giống VibeBlazeup / login widget): chỉ gửi email → danh sách
  /// tenant kèm verificationKey mới.
  Future<List<TenantOption>> fetchTenants(String email) async {
    final res = await http
        .post(
          _uri('/auth-api/sign-in/credentials'),
          headers: _headers(auth: false),
          body: jsonEncode({'email': email.trim()}),
        )
        .timeout(requestTimeout);
    debugPrint('[login] tenants HTTP ${res.statusCode}');
    final json = decodeOrThrow(res, service: 'Lấy tenant');
    final data = json is Map ? json['data'] : null;
    if (data is! Map) return [];
    return TenantOption.listFrom(Map<String, dynamic>.from(data));
  }

  /// Đăng nhập lại bằng email/mật khẩu đã lưu, vào đúng tenant cũ
  /// (lấy verificationKey mới như bước 1).
  Future<void> quickLogin() async {
    if (!hasSavedCredentials) throw ApiException('Chưa lưu mật khẩu');
    final tenants = await fetchTenants(email);
    final t =
        tenants.where((t) => t.id == tenantId).firstOrNull ??
        (tenants.length == 1 ? tenants.first : null);
    if (t == null) throw ApiException('Không tìm thấy tenant đã lưu');
    final more = await login(email: email, password: _password, tenant: t);
    if (more != null) throw ApiException('BE vẫn yêu cầu chọn tenant');
  }

  Future<void> loadMe() async {
    final json = await _authed(
      (h) => http.get(_uri('/auth-api/current-user'), headers: h),
    );
    final data = envelopeObject(json);
    final emp = data?['employee'];
    if (emp is Map) {
      final general = emp['generalInfo'];
      final personal = emp['personalInfo'];
      final name =
          str(personal is Map ? personal['legalFullName'] : null) ??
          str(
            general is Map
                ? [
                    general['firstName'],
                    general['lastName'],
                  ].where((e) => e != null).join(' ')
                : null,
          ) ??
          email;
      final id = str(emp['_id']);
      if (id != null) me = Person(id, name, email: email);
    }
  }

  /// Gọi API kèm token; 401 → đăng nhập lại bằng mật khẩu đã lưu rồi gọi lại.
  Future<dynamic> _authed(
    Future<http.Response> Function(Map<String, String> h) call,
  ) async {
    var res = await call(_headers()).timeout(requestTimeout);
    if (res.statusCode == 401 && hasSavedCredentials) {
      await quickLogin();
      res = await call(_headers()).timeout(requestTimeout);
    }
    return decodeOrThrow(res, service: 'BlazeUp');
  }

  Future<void> _save() => Store.writeJson(_key, {
    'email': email,
    'password': _password,
    'tenantId': tenantId,
    'tenantName': tenantName,
    'accessToken': accessToken,
  });

  /// Mở app: có token thì dùng, hỏng thì tự đăng nhập lại.
  Future<void> restore() async {
    final m = await Store.readJson(_key);
    email = str(m['email']) ?? '';
    _password = str(m['password']) ?? '';
    tenantId = str(m['tenantId']) ?? '';
    tenantName = str(m['tenantName']) ?? '';
    accessToken = str(m['accessToken']) ?? '';
    if (!isLoggedIn && !hasSavedCredentials) return;
    try {
      if (isLoggedIn) {
        await loadMe();
      } else {
        await quickLogin();
      }
    } catch (_) {
      accessToken = '';
    }
  }

  /// Đăng xuất: xoá token và mật khẩu, giữ email để điền sẵn.
  Future<void> logout() async {
    accessToken = '';
    _password = '';
    me = null;
    await _save();
  }

  // ---------------- Task (project-api) ----------------

  Future<List<Taxonomy>> projects() async {
    final json = await _authed(
      (h) => http.get(
        _uri('/project-api/projects', {'page': '1', 'limit': '200'}),
        headers: h,
      ),
    );
    return envelopeList(
      json,
    ).map(Taxonomy.fromJson).whereType<Taxonomy>().toList();
  }

  /// type: STATUS | PRIORITY | TASK_TYPE.
  Future<List<Taxonomy>> settings(String type, String projectId) async {
    final json = await _authed(
      (h) => http.get(
        _uri('/project-api/project-settings', {
          'type': type,
          'projectIds[]': projectId,
        }),
        headers: h,
      ),
    );
    final list =
        envelopeList(json).map(Taxonomy.fromJson).whereType<Taxonomy>().toList()
          ..sort((a, b) => (a.order ?? 1 << 30).compareTo(b.order ?? 1 << 30));
    return list;
  }

  Future<List<Person>> searchEmployees(String search) async {
    final json = await _authed(
      (h) => http.get(
        _uri('/project-api/external/employees', {
          'search': search,
          'limit': '30',
        }),
        headers: h,
      ),
    );
    final out = <Person>[];
    for (final j in envelopeList(json)) {
      final id = str(j['_id'] ?? j['id']);
      if (id == null) continue;
      final g = j['generalInfo'];
      final name =
          str(j['legalName'] ?? j['name'] ?? j['fullName']) ??
          str(
            g is Map
                ? [
                    g['firstName'],
                    g['middleName'],
                    g['lastName'],
                  ].where((e) => e != null).join(' ')
                : null,
          ) ??
          id;
      out.add(Person(id, name, email: str(j['workEmail'] ?? j['email'])));
    }
    return out;
  }

  // ---------------- Task list ----------------

  /// Task của project (mọi người được giao), lọc theo milestone nếu có.
  Future<TaskPage> tasks({
    required List<String> projectIds,
    String? milestoneId,
    int maxPages = 10,
  }) async {
    if (me == null) throw ApiException('Chưa đăng nhập');
    if (projectIds.isEmpty)
      throw ApiException('Chưa có project nào được cấu hình');

    final out = <TaskItem>[];
    var total = 0;
    await Future.wait(
      projectIds.map((pid) async {
        var loaded = 0;
        for (var page = 1; page <= maxPages; page++) {
          final json = await _authed(
            (h) => http.get(
              _uri('/project-api/task', {
                'projectIds': pid,
                if (milestoneId != null) 'mileStones': milestoneId,
                'flat': 'true',
                'page': '$page',
                'limit': '100',
              }),
              headers: h,
            ),
          );
          final raw = envelopeList(json);
          if (page == 1) {
            total += json is Map ? (json['total'] as num?)?.toInt() ?? 0 : 0;
          }
          if (raw.isEmpty) break;
          loaded += raw.length;
          for (final j in raw) {
            final id = str(j['_id']);
            if (id == null) continue;
            final taskNum = str(j['id'] ?? j['taskId']);
            final title = str(j['title']);
            if (title == null) continue;
            final status = j['status'];
            final statusId = str(status is Map ? status['_id'] : null) ?? '';
            final statusName = str(status is Map ? status['name'] : null) ?? '';
            final statusColor = str(status is Map ? status['colorCode'] : null);
            final statusBg = str(
              status is Map ? status['backgroundColor'] : null,
            );
            final priority = j['priority'];
            final priorityName = str(priority is Map ? priority['name'] : null);
            final project = j['project'];
            final projectId = str(project is Map ? project['_id'] : null);
            final projectName = str(project is Map ? project['name'] : null);
            final assignee = j['assignee'];
            final assignees = j['assignees'];
            final firstAssignee = assignee is Map
                ? assignee
                : (assignees is List && assignees.isNotEmpty
                      ? assignees.first
                      : null);
            final assigneeName = str(
              firstAssignee is Map
                  ? firstAssignee['legalName'] ?? firstAssignee['name']
                  : null,
            );
            final assigneeId = str(
              firstAssignee is Map
                  ? firstAssignee['_id'] ?? firstAssignee['id']
                  : firstAssignee,
            );
            final createdAt = DateTime.tryParse(
              str(j['createdAt']) ?? '',
            )?.toLocal();
            final rawMs = j['mileStones'] ?? j['milestones'];
            Map<String, String?>? milestones;
            if (rawMs is List) {
              milestones = {};
              for (final m in rawMs) {
                final mid = str(m is Map ? m['_id'] ?? m['id'] : m);
                if (mid != null) {
                  milestones[mid] = m is Map ? str(m['name']) : null;
                }
              }
            }
            out.add(
              TaskItem(
                id: id,
                taskNumber: taskNum ?? id,
                title: title,
                statusId: statusId,
                statusName: statusName,
                statusColor: statusColor,
                statusBg: statusBg,
                projectId: projectId,
                projectName: projectName,
                priorityName: priorityName,
                assigneeId: assigneeId,
                assigneeName: assigneeName,
                createdAt: createdAt,
                milestones: milestones,
              ),
            );
          }
          final pageTotal = json is Map
              ? (json['total'] as num?)?.toInt() ?? 0
              : 0;
          if (loaded >= pageTotal || raw.length < 100) break;
        }
      }),
    );

    out.sort(
      (a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
    );
    return TaskPage(out, total < out.length ? out.length : total);
  }

  Future<void> updateTaskStatus(String taskId, String statusId) =>
      updateTasksStatus([taskId], statusId);

  Future<void> updateTasksStatus(List<String> taskIds, String statusId) async {
    if (taskIds.isEmpty) return;
    await _authed(
      (h) => http.patch(
        _uri('/project-api/task/multiple'),
        headers: h,
        body: jsonEncode({'ids': taskIds, 'status': statusId}),
      ),
    );
  }

  Future<void> updateTasksMilestone(
    List<String> taskIds,
    String milestoneId,
  ) async {
    if (taskIds.isEmpty) return;
    await _authed(
      (h) => http.patch(
        _uri('/project-api/task/multiple'),
        headers: h,
        body: jsonEncode({
          'ids': taskIds,
          'mileStones': [milestoneId],
        }),
      ),
    );
  }

  Future<CreatedTask> createTask({
    required String title,
    required String description,
    required String projectId,
    String? statusId,
    String? priorityId,
    required String taskType,
    required String assigneeId,
    String? milestoneId,
  }) async {
    final body = {
      'title': title.trim(),
      'project': projectId,
      'type': 'Task',
      'taskType': taskType,
      'status': ?statusId,
      'priority': ?priorityId,
      'assignee': assigneeId,
      'assignees': [assigneeId],
      if (milestoneId != null) ...{
        'milestone': milestoneId,
        'mileStones': [milestoneId],
      },
      if (description.trim().isNotEmpty)
        'description': {'message': description.trim()},
    };
    final json = await _authed(
      (h) => http.post(
        _uri('/project-api/task'),
        headers: h,
        body: jsonEncode(body),
      ),
    );
    final data = envelopeObject(json) ?? {};
    final objectId = str(data['_id']) ?? '';
    final number = str(data['id']) ?? str(data['taskId']);
    if (number == null) {
      throw ApiException('Đã tạo task nhưng không đọc được mã task');
    }
    return CreatedTask(objectId, number);
  }

  // ---------------- Messenger (messaging-api) ----------------

  /// URL gửi tin vào hội thoại tên [name]: kênh đã tham gia, không có thì DM nhóm.
  Future<Uri> _sendUriByName(String name) async {
    final want = name.trim().toLowerCase();
    final channelId = await _channelIdByName(want);
    if (channelId != null) {
      return _uri('/messaging-api/channels/$channelId/messages');
    }
    final json = await _authed(
      (h) => http.get(_uri('/messaging-api/dms'), headers: h),
    );
    final dms = envelopeList(
      json is Map && json['dms'] is List ? json['dms'] : json,
    );
    final seen = <String>[..._seenChannels];
    for (final d in dms) {
      final n = str(d['groupName'] ?? d['name'] ?? d['displayName']);
      if (n != null) seen.add(n);
      if (n?.trim().toLowerCase() != want) continue;
      final id = str(d['conversationId'] ?? d['_id'] ?? d['id']);
      if (id == null) continue;
      return _uri('/messaging-api/dms', {
        'action': 'messages',
        'messageAction': 'send',
        'conversationId': id,
      });
    }
    throw ApiException(
      'Không tìm thấy nhóm "$name". App thấy ${seen.length} kênh/nhóm: '
      '${seen.take(30).join(', ')}',
    );
  }

  final List<String> _seenChannels = [];

  Future<String?> _channelIdByName(String want) async {
    _seenChannels.clear();
    for (var page = 1; page <= 10; page++) {
      final json = await _authed(
        (h) => http.get(
          _uri('/messaging-api/channels', {
            'view': 'joined',
            'page': '$page',
            'limit': '100',
          }),
          headers: h,
        ),
      );
      final list = envelopeList(json);
      for (final c in list) {
        final n = str(c['name']);
        if (n != null) _seenChannels.add(n);
        if (n?.trim().toLowerCase() == want) {
          final id = str(c['channelId'] ?? c['_id'] ?? c['id']);
          if (id != null) return id;
        }
      }
      if (list.length < 100) break;
    }
    return null;
  }

  /// Nhân viên để tag: id là `_id` của lookup (đúng id messenger dùng cho mention).
  Future<({String id, String name, String? email})> messengerPerson(
    String name,
  ) async {
    final json = await _authed(
      (h) => http.get(
        _uri('/messaging-api/lookups/employees', {
          'isActive': 'true',
          'status': 'ACTIVE',
          'limit': '100',
          'search': name.split(' ').first,
        }),
        headers: h,
      ),
    );
    final people = envelopeList(json);
    final want = name.trim().toLowerCase();
    // "Điền Dương (Dane)" → còn khớp được "Điền Dương" khi danh bạ không có biệt danh.
    final core = want.replaceAll(RegExp(r'\s*\(.*\)\s*$'), '');
    String nameOf(Map<String, dynamic> p) =>
        (str(p['name']) ?? '').trim().toLowerCase();
    final hit =
        people.where((p) => nameOf(p) == want).firstOrNull ??
        people.where((p) => nameOf(p) == core).firstOrNull ??
        people.where((p) => nameOf(p).contains(core)).firstOrNull;
    final id = hit == null ? null : str(hit['_id'] ?? hit['id']);
    if (hit == null || id == null) {
      throw ApiException('Không tìm thấy "$name" trong danh bạ messenger');
    }
    return (
      id: id,
      name: str(hit['name']) ?? name,
      email: str(hit['workEmail'] ?? hit['email']),
    );
  }

  /// Gửi [text] vào kênh; `@[mentionName]` đầu tiên trong text thành tag thật.
  Future<void> sendChannelMessage({
    required String channelName,
    required String text,
    required String mentionName,
  }) async {
    final sendUri = await _sendUriByName(channelName);
    final person = await messengerPerson(mentionName);
    final token = '@$mentionName';
    final at = text.indexOf(token);
    String esc(String s) => s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('\n', '<br>');
    final span =
        '<span data-type="mention" data-mention-id="${person.id}" '
        'data-mention-label="${esc(person.name)}">@${esc(person.name)}</span>';
    final body = at < 0
        ? '$span<br>${esc(text)}'
        : '${esc(text.substring(0, at))}$span${esc(text.substring(at + token.length))}';
    final rand = DateTime.now().millisecondsSinceEpoch.remainder(1 << 30);
    await _authed(
      (h) => http.post(
        sendUri,
        headers: h,
        body: jsonEncode({
          'body': body,
          'clientMessageId':
              'm_${DateTime.now().microsecondsSinceEpoch}_${rand.toRadixString(36)}',
          'mentions': [
            {'type': 'user', 'userId': person.id, 'userEmail': ?person.email},
          ],
        }),
      ),
    );
  }
}
