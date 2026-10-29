import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:url_launcher/url_launcher.dart';

import 'tenant_session.dart';

/// Chi tiết ticket giống RaiseTicketDetail của app thật: thông tin đầy đủ,
/// file đính kèm (ảnh xem được), 3 tab All / Comments / Activity và ô gửi
/// comment (REGULAR / INTERNAL).
class TicketDetailPage extends StatefulWidget {
  final TenantSession session;
  final String ticketId;
  final String scope;

  const TicketDetailPage({
    super.key,
    required this.session,
    required this.ticketId,
    required this.scope,
  });

  @override
  State<TicketDetailPage> createState() => _TicketDetailPageState();
}

enum _FeedTab { all, comments, activity }

class _TicketDetailPageState extends State<TicketDetailPage> {
  Map<String, dynamic>? _ticket;
  List<Map<String, dynamic>> _history = [];
  String? _error;
  bool _loading = true;
  bool _sending = false;
  bool _internal = false;
  _FeedTab _tab = _FeedTab.all;
  final _comment = TextEditingController();
  final _scroll = ScrollController();

  TenantSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    s.clearPresignedCache();
    _load();
  }

  Future<void> _load({bool scrollToEnd = false}) async {
    setState(() {
      _loading = _ticket == null;
      _error = null;
    });
    try {
      final t = await s.getTicket(widget.ticketId, widget.scope);
      final id = t['_id']?.toString() ?? widget.ticketId;
      List<Map<String, dynamic>> history = [];
      try {
        history = await s.getTicketHistory(id);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _ticket = t;
        _history = history;
      });
      if (scrollToEnd) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(_scroll.position.maxScrollExtent,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut);
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    final id = _ticket?['_id']?.toString();
    if (text.isEmpty || id == null) return;
    setState(() => _sending = true);
    try {
      // Web gửi HTML từ rich-text editor → bọc <p>, xuống dòng thành <br>.
      final escaped = const HtmlEscape().convert(text).replaceAll('\n', '<br>');
      await s.addComment(id, widget.scope, '<p>$escaped</p>',
          noteType: _internal ? 'INTERNAL' : 'REGULAR');
      _comment.clear();
      if (_tab == _FeedTab.activity) _tab = _FeedTab.comments;
      await _load(scrollToEnd: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Gửi comment lỗi: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _ticket;
    return Scaffold(
      appBar: AppBar(
        title: Text(t == null ? 'Ticket' : '#${t['ticketNumber'] ?? ''}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
                child: Text(s.displayName,
                    style: Theme.of(context).textTheme.labelMedium)),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : t == null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error ?? 'Lỗi', textAlign: TextAlign.center),
                    TextButton(onPressed: _load, child: const Text('Thử lại')),
                  ]),
                )
              : Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () {
                          s.clearPresignedCache();
                          return _load();
                        },
                        child: ListView(
                          controller: _scroll,
                          padding: const EdgeInsets.all(16),
                          children: [
                            _header(t),
                            const SizedBox(height: 12),
                            _infoCard(t),
                            ..._description(t),
                            ..._attachmentsSection(
                                'File đính kèm', _refs(t['attachmentRefs'])),
                            const SizedBox(height: 16),
                            _feedTabs(t),
                            const SizedBox(height: 8),
                            ..._feed(t),
                          ],
                        ),
                      ),
                    ),
                    _composer(),
                  ],
                ),
    );
  }

  // ---------------- Header + info ----------------

  Widget _header(Map<String, dynamic> t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t['subject']?.toString() ?? '',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          _chip(
              _label(t['statusMeta']).isNotEmpty
                  ? _label(t['statusMeta'])
                  : t['status']?.toString(),
              Colors.blue),
          _chip(_name(t['priority']), Colors.orange),
          _chip(t['approvalStatus']?.toString(), Colors.purple),
          _chip(t['ticketType']?.toString(), Colors.blueGrey),
        ]),
      ],
    );
  }

  Widget _infoCard(Map<String, dynamic> t) {
    final rows = <MapEntry<String, String>>[
      MapEntry('Người yêu cầu', _name(t['requestedBy'])),
      MapEntry('Email', _email(t['requestedBy'])),
      MapEntry('Support team', _name(t['supportTeam'])),
      MapEntry('Query type', _name(t['queryType'])),
      MapEntry('Sub type', _name(t['subType'])),
      MapEntry('Assignee', _names(t['assignees'])),
      MapEntry('CC', _names(t['ccList'])),
      MapEntry('Legal entity', _name(t['legalEntity'])),
      MapEntry('Campus', _name(t['campus'])),
      MapEntry('Location', _name(t['location'])),
      MapEntry('Customer', _name(t['customer'])),
      MapEntry('Project', _name(t['project'])),
      MapEntry('Asset', _name(t['asset'])),
      MapEntry('Ngày tạo', _time(t['createdAt'])),
      MapEntry('Ngày yêu cầu', _time(t['requestDate'])),
      MapEntry('Target date', _time(t['targetDate'])),
      MapEntry('SLA', _time(t['slaDate'])),
      MapEntry('Resolved', _time(t['resolvedDate'])),
      MapEntry('Closed', _time(t['closedDate'])),
      MapEntry('Cập nhật', _time(t['updatedAt'])),
    ].where((e) => e.value.isNotEmpty);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(children: [
          for (final e in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 110,
                    child: Text(e.key,
                        style: const TextStyle(color: Colors.grey))),
                Expanded(child: SelectableText(e.value)),
              ]),
            ),
        ]),
      ),
    );
  }

  List<Widget> _description(Map<String, dynamic> t) {
    final text = _htmlToText(t['description']?.toString());
    if (text.isEmpty) return [];
    return [
      const SizedBox(height: 16),
      Text('Mô tả', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      SelectableText(text),
    ];
  }

  List<Widget> _attachmentsSection(
      String title, List<Map<String, dynamic>> refs) {
    if (refs.isEmpty) return [];
    return [
      const SizedBox(height: 16),
      Text('$title (${refs.length})',
          style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 8),
      _AttachmentWrap(session: s, refs: refs),
    ];
  }

  // ---------------- Feed: All / Comments / Activity ----------------

  Widget _feedTabs(Map<String, dynamic> t) {
    final c = _comments(t).length;
    final a = _activities().length;
    return SegmentedButton<_FeedTab>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: _FeedTab.all, label: Text('All (${c + a})')),
        ButtonSegment(value: _FeedTab.comments, label: Text('Comments ($c)')),
        ButtonSegment(value: _FeedTab.activity, label: Text('Activity ($a)')),
      ],
      selected: {_tab},
      onSelectionChanged: (v) => setState(() => _tab = v.first),
    );
  }

  List<Widget> _feed(Map<String, dynamic> t) {
    final items = <MapEntry<String, Widget>>[];
    if (_tab != _FeedTab.activity) {
      for (final c in _comments(t)) {
        items
            .add(MapEntry(c['createdAt']?.toString() ?? '', _commentBubble(c)));
      }
    }
    if (_tab != _FeedTab.comments) {
      for (final h in _activities()) {
        items.add(MapEntry(h.time, _activityTile(h)));
      }
    }
    items.sort((a, b) => a.key.compareTo(b.key));
    if (items.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(
              child: Text('Chưa có dữ liệu',
                  style: TextStyle(color: Colors.grey))),
        )
      ];
    }
    return items.map((e) => e.value).toList();
  }

  List<Map<String, dynamic>> _comments(Map<String, dynamic> t) {
    final raw = t['comments'];
    if (raw is! List) return [];
    return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }

  /// Audit trail → các dòng thay đổi. Bỏ bản ghi chỉ thêm comment (đã có ở
  /// tab Comments), giống app thật.
  List<_Activity> _activities() {
    final out = <_Activity>[];
    for (final h in _history) {
      final by = _name(h['lastUpdatedBy']).isNotEmpty
          ? _name(h['lastUpdatedBy'])
          : _name((h['to'] is Map ? h['to'] : {})['lastUpdatedBy']);
      final time = h['createdAt']?.toString() ?? '';
      if (h['action'] == 'add') {
        out.add(_Activity(by, time, ['đã tạo ticket']));
        continue;
      }
      final from = h['from'] is Map ? Map<String, dynamic>.from(h['from']) : {};
      final to = h['to'] is Map ? Map<String, dynamic>.from(h['to']) : {};
      final lines = <String>[];
      for (final key in to.keys) {
        if (_ignoredKeys.contains(key)) continue;
        final label = _fieldLabels[key] ?? key;
        if (key == 'attachmentRefs' || key == 'attachments') {
          lines.add('cập nhật $label');
          continue;
        }
        // BE luôn gửi kèm vài field ngữ cảnh (vd supportTeam) trong `to` dù
        // không đổi — chỉ hiện khi `from` cũng có field đó, trừ các field
        // vốn được set lần đầu (assignee, target date...).
        if (!from.containsKey(key) && !_firstSetKeys.contains(key)) continue;
        final a = _fmt(key, from[key]);
        final b = _fmt(key, to[key]);
        if (a == b) continue;
        lines.add(a.isEmpty ? '$label: $b' : '$label: $a → $b');
      }
      if (lines.isNotEmpty) out.add(_Activity(by, time, lines));
    }
    return out;
  }

  static const _ignoredKeys = {
    'comments',
    'lastUpdatedBy',
    'updatedAt',
    'isHistory',
    '_id',
    'statusMeta',
    '__v',
  };

  static const _firstSetKeys = {
    'assignees',
    'ccList',
    'targetDate',
    'firstRespondedAt',
    'resolvedDate',
    'closedDate',
    'status',
    'priority',
  };

  static const _fieldLabels = {
    'firstRespondedAt': 'Phản hồi đầu tiên',
    'resolvedDate': 'Resolved',
    'closedDate': 'Closed',
    'status': 'Status',
    'priority': 'Priority',
    'assignees': 'Assignee',
    'supportTeam': 'Support team',
    'queryType': 'Query type',
    'subType': 'Sub type',
    'ccList': 'CC',
    'targetDate': 'Target date',
    'description': 'Mô tả',
    'subject': 'Tiêu đề',
    'approvalStatus': 'Approval',
    'attachmentRefs': 'file đính kèm',
    'attachments': 'file đính kèm',
    'customer': 'Customer',
    'project': 'Project',
    'asset': 'Asset',
    'location': 'Location',
  };

  String _fmt(String key, dynamic v) {
    if (v == null) return '';
    if (key.toLowerCase().contains('date') || key.endsWith('At')) {
      return _time(v);
    }
    if (key == 'description') return _htmlToText(v.toString());
    if (v is List) return _names(v);
    if (v is Map) return _name(v);
    return v.toString();
  }

  Widget _activityTile(_Activity a) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 2, right: 8),
          child: Icon(Icons.history, size: 18, color: Colors.grey),
        ),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.by.isEmpty ? 'Hệ thống' : a.by,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            for (final l in a.lines)
              Text(l, style: const TextStyle(fontSize: 13)),
            Text(_time(a.time),
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ]),
        ),
      ]),
    );
  }

  bool _isMine(Map<String, dynamic> c) {
    final by = c['createdBy'];
    final id = by is Map ? by['_id']?.toString() : by?.toString();
    if (id == null) return false;
    final me = s.userLogin;
    return id == me.data?.id || id == me.getUserId();
  }

  Widget _commentBubble(Map<String, dynamic> c) {
    final mine = _isMine(c);
    final internal = c['noteType'] == 'INTERNAL';
    final scheme = Theme.of(context).colorScheme;
    final files = _refs(c['linkedAttachmentRefs']);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        decoration: BoxDecoration(
          color: internal
              ? Colors.amber.withValues(alpha: 0.18)
              : mine
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [_name(c['createdBy']), if (internal) '· Internal'].join(' '),
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
            const SizedBox(height: 4),
            SelectableText(_htmlToText(c['message']?.toString())),
            if (files.isNotEmpty) ...[
              const SizedBox(height: 6),
              _AttachmentWrap(session: s, refs: files, size: 72),
            ],
            const SizedBox(height: 4),
            Text(_time(c['createdAt']),
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              ChoiceChip(
                label: const Text('Regular'),
                selected: !_internal,
                onSelected: (_) => setState(() => _internal = false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Internal'),
                selected: _internal,
                onSelected: (_) => setState(() => _internal = true),
              ),
            ]),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _comment,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: _internal
                          ? 'Ghi chú nội bộ (requester không thấy)…'
                          : 'Viết comment…',
                    ),
                  ),
                ),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Helpers ----------------

  Widget _chip(String? text, Color color) {
    if ((text ?? '').isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text!,
          style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }

  static List<Map<String, dynamic>> _refs(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .where((e) => (e['key'] ?? e['url'] ?? '').toString().isNotEmpty)
        .toList();
  }

  static String _label(dynamic v) =>
      v is Map ? (v['label'] ?? v['name'] ?? '').toString() : '';

  static String _name(dynamic v) {
    if (v is Map) {
      return (v['name'] ?? v['label'] ?? v['title'] ?? v['email'] ?? '')
          .toString();
    }
    return v?.toString() ?? '';
  }

  static String _email(dynamic v) =>
      v is Map ? (v['email'] ?? '').toString() : '';

  static String _names(dynamic v) {
    if (v is! List) return '';
    return v.map(_name).where((e) => e.isNotEmpty).join(', ');
  }

  static String _time(dynamic v) {
    final t = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    if (t == null) return '';
    String two(int x) => x.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  /// HTML từ editor web → text: giữ xuống dòng cho p/br/li, tách mention.
  static String _htmlToText(String? html) {
    if ((html ?? '').trim().isEmpty) return '';
    final normalized = html!
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>|</div>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
        .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
        // Mention là <span class="mention">…</span> dính liền chữ sau.
        .replaceAllMapped(RegExp(r'(</span>)(?=\S)', caseSensitive: false),
            (m) => '${m[1]} ');
    final text = html_parser.parse(normalized).body?.text ?? '';
    return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }
}

class _Activity {
  final String by;
  final String time;
  final List<String> lines;
  _Activity(this.by, this.time, this.lines);
}

/// Danh sách file đính kèm: ảnh hiện thumbnail (chạm → xem toàn màn hình),
/// file khác hiện ô tên file (chạm → mở bằng app ngoài).
class _AttachmentWrap extends StatelessWidget {
  final TenantSession session;
  final List<Map<String, dynamic>> refs;
  final double size;

  const _AttachmentWrap(
      {required this.session, required this.refs, this.size = 96});

  static bool _isImage(Map<String, dynamic> r) {
    final mime = (r['mime'] ?? r['type'] ?? '').toString().toLowerCase();
    if (mime.startsWith('image')) return true;
    final name = (r['filename'] ?? r['key'] ?? '').toString().toLowerCase();
    return RegExp(r'\.(png|jpe?g|gif|webp|heic|bmp)$').hasMatch(name) ||
        const {'png', 'jpg', 'jpeg', 'gif', 'webp', 'heic'}.contains(mime);
  }

  Future<String?> _url(Map<String, dynamic> r) async {
    final provider = (r['provider'] ?? '').toString();
    final key = (r['key'] ?? '').toString();
    if (provider.isNotEmpty && key.isNotEmpty) {
      final u = await session.presignedUrl(provider, key);
      if (u != null) return u;
    }
    final url = r['url']?.toString();
    return (url ?? '').isEmpty ? null : url;
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in refs)
          FutureBuilder<String?>(
            future: _url(r),
            builder: (context, snap) {
              final url = snap.data;
              final name =
                  (r['filename'] ?? r['key'] ?? '').toString().split('/').last;
              if (_isImage(r)) {
                return GestureDetector(
                  onTap: url == null
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => _ImageViewer(url: url, title: name))),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: size,
                      height: size,
                      color: Colors.grey.shade200,
                      child: url == null
                          ? Center(
                              child: snap.connectionState ==
                                      ConnectionState.waiting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2))
                                  : const Icon(Icons.broken_image,
                                      color: Colors.grey))
                          : Image.network(url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.broken_image,
                                  color: Colors.grey)),
                    ),
                  ),
                );
              }
              return ActionChip(
                avatar: const Icon(Icons.insert_drive_file, size: 18),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(name, overflow: TextOverflow.ellipsis),
                ),
                onPressed: url == null
                    ? null
                    : () => launchUrl(Uri.parse(url),
                        mode: LaunchMode.externalApplication),
              );
            },
          ),
      ],
    );
  }
}

class _ImageViewer extends StatelessWidget {
  final String url;
  final String title;
  const _ImageViewer({required this.url, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            onPressed: () =>
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(child: Image.network(url)),
      ),
    );
  }
}
