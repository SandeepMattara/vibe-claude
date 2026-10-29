import 'package:hros_app_commonwidgets/push_notification/notification_payload.dart';

/// 1 dòng feed thông báo (chuông web) — `GET notification-api/notifications`.
/// BE (feed.service.ts) trả đúng: id, module, event, entityId, title, body,
/// deepLink, webUrl, readAt (null = chưa đọc), createdAt.
class AppNotificationModel {
  AppNotificationModel({
    required this.id,
    this.module,
    this.event,
    this.entityId,
    this.title,
    this.body,
    this.deepLink,
    this.webUrl,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String? module;
  final String? event;
  final String? entityId;
  final String? title;
  final String? body;
  final String? deepLink;
  final String? webUrl;
  DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => readAt != null;

  /// Giống `resolveTarget` web: event `*-deleted` → không mở; còn lại cần
  /// webUrl (path cùng origin) hoặc deepLink. BE trả '' khi module chưa có
  /// route → chỉ đánh dấu đã đọc.
  bool get hasTarget {
    if ((event ?? '').endsWith('-deleted')) return false;
    final url = webUrl ?? '';
    if (url.startsWith('/') && !url.startsWith('//')) return true;
    return (deepLink ?? '').isNotEmpty;
  }

  List<String> get _webSegments =>
      Uri.tryParse(webUrl ?? '')
          ?.pathSegments
          .where((s) => s.isNotEmpty)
          .toList() ??
      const [];

  /// Thông báo mở chi tiết ticket (module TICKET, trừ roster — roster mở màn
  /// Roster). BE ticket-event-publisher: entityId = ticket _id, webUrl
  /// `/<desk|msp|support>/ticket/<ticketNumber>`.
  bool get isTicketDetail {
    if ((module ?? '').toUpperCase() != 'TICKET') return false;
    final seg = _webSegments;
    final roster = (event ?? '').startsWith('roster-') ||
        (seg.isNotEmpty && seg.last == 'roster');
    return !roster;
  }

  /// Scope ticket lấy từ webUrl như web (`/desk/...` → desk); thiếu → desk.
  String get ticketScope {
    final seg = _webSegments;
    return seg.isNotEmpty ? seg.first.toLowerCase() : 'desk';
  }

  /// `_id` ticket: deepLink `blazeup://tickets/<_id>` → entityId.
  String? get ticketId {
    final uri = Uri.tryParse(deepLink ?? '');
    if (uri != null && uri.host.toLowerCase() == 'tickets') {
      final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (seg.isNotEmpty) return seg.first;
    }
    return entityId;
  }

  /// Title BE dạng "<entity>: <hành động>" (vd "Ticket #636: System assigned
  /// you") → web tách entity (dòng nhỏ màu primary) + action (dòng chính).
  ({String entity, String action}) get splitTitle =>
      splitNotificationTitle(title ?? '');

  /// BE expense gửi `blazeup://expenses/expense-reports/<reportCode>` |
  /// `.../my-expenses/<expenseId>` | `.../my-expenses` (expense-push.ts), còn
  /// expense lib chỉ hiểu `expense://report/<reportId>` | `expense://expense/<id>`
  /// → đổi để mở đúng màn (report dùng entityId = report _id).
  String? get mobileDeepLink {
    final uri = Uri.tryParse(deepLink ?? '');
    if (uri == null ||
        uri.scheme.toLowerCase() != 'blazeup' ||
        uri.host.toLowerCase() != 'expenses') {
      return deepLink;
    }
    final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (seg.length >= 2 && seg[1] == 'my-expenses') {
      return seg.length >= 3
          ? 'expense://expense/${seg[2]}'
          : 'expense://expenses';
    }
    if (seg.length >= 2 && (entityId ?? '').isNotEmpty) {
      return 'expense://report/$entityId';
    }
    return 'expense://dashboard';
  }

  NotificationPayload toPayload() => NotificationPayload(
        title: title,
        body: body,
        deepLink: mobileDeepLink,
        webUrl: webUrl,
        module: module,
        entityId: entityId,
        event: event,
        data: const {},
      );

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    String? str(Object? v) {
      final s = v?.toString();
      return (s == null || s.isEmpty) ? null : s;
    }

    return AppNotificationModel(
      id: str(json['id']) ?? str(json['_id']) ?? '',
      module: str(json['module']),
      event: str(json['event']),
      entityId: str(json['entityId']),
      title: str(json['title']),
      body: str(json['body']),
      deepLink: str(json['deepLink']),
      webUrl: str(json['webUrl']),
      readAt: DateTime.tryParse(json['readAt']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }
}

/// "MSP #MSP-85" / "Case #CASE-12" đã mang loại trong mã → giữ "#MSP-85";
/// "Ticket #636" giữ nguyên (port `dropRedundantPrefix` web).
String dropRedundantPrefix(String entity) {
  final match = RegExp(r'^(\S+)\s+#(\S+)$').firstMatch(entity);
  if (match == null) return entity;
  final kind = match.group(1)!;
  final ref = match.group(2)!;
  return ref.toLowerCase().startsWith(kind.toLowerCase()) ? '#$ref' : entity;
}

/// Port `splitNotificationTitle` web: không có ': ' → cả title là action.
({String entity, String action}) splitNotificationTitle(String title) {
  final at = title.indexOf(': ');
  if (at <= 0) return (entity: '', action: title);
  return (
    entity: dropRedundantPrefix(title.substring(0, at)),
    action: title.substring(at + 2),
  );
}

class AppNotificationListResponse {
  AppNotificationListResponse({required this.items, this.nextCursor});

  final List<AppNotificationModel> items;

  /// `pagination.nextCursor` (null = hết). Web chỉ dựa vào field này.
  final String? nextCursor;

  bool get hasMore => nextCursor != null;

  /// `{data: [...], pagination: {nextCursor, hasMore}}` (có thể kèm
  /// statusCode — bỏ qua).
  factory AppNotificationListResponse.fromJson(dynamic json) {
    final map = json is Map ? json : const {};
    final data = map['data'];
    final pagination =
        map['pagination'] is Map ? map['pagination'] as Map : const {};
    final cursor = pagination['nextCursor']?.toString();
    return AppNotificationListResponse(
      items: data is List
          ? data
              .whereType<Map>()
              .map((e) =>
                  AppNotificationModel.fromJson(Map<String, dynamic>.from(e)))
              .where((e) => e.id.isNotEmpty)
              .toList()
          : [],
      nextCursor: (cursor == null || cursor.isEmpty) ? null : cursor,
    );
  }
}

/// Body `POST notification-api/notifications/read` (MarkReadDto): BE nhận
/// ĐÚNG MỘT trong `ids` (không rỗng) hoặc `all: true` — gửi cả hai → 400.
/// (Model cùng tên ở common-widgets nhánh dev_new vẫn gửi cả hai.)
Map<String, dynamic> markReadBody(
    {List<String> ids = const [], bool all = false}) {
  if (all) return {'all': true};
  return {'ids': ids};
}
