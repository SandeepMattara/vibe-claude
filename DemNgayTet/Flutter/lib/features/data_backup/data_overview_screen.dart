import 'package:flutter/material.dart';

import '../../core/db/app_database.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import '../calendar/data/task_store.dart';
import '../family/models/family_models.dart';
import 'backup_service.dart';

/// Tổng hợp mọi dữ liệu người dùng đã nhập, theo từng loại lịch; xuất / nhập JSON.
class DataOverviewScreen extends StatefulWidget {
  const DataOverviewScreen({super.key});

  @override
  State<DataOverviewScreen> createState() => _DataOverviewScreenState();
}

const _calendars = [
  ('work', 'Công việc', Icons.work_outline, Color(0xFF1565C0)),
  ('family', 'Gia đình', Icons.people_outline, Color(0xFFE65100)),
  ('catholic', 'Công Giáo', Icons.church_outlined, Color(0xFFFF6D00)),
  ('buddhist', 'Phật giáo', Icons.brightness_high_outlined, Color(0xFFF57F17)),
];

String _two(int v) => v.toString().padLeft(2, '0');
String _dmy(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

class _DataOverviewScreenState extends State<DataOverviewScreen> {
  bool _loading = true;
  Map<String, List<CalendarTask>> _tasks = {};
  List<Person> _persons = [];
  List<FamilyEvent> _events = [];
  List<LedgerEntry> _ledger = [];

  @override
  void initState() {
    super.initState();
    _load().then((_) => BackupService.writeAutoBackup());
  }

  Future<void> _load() async {
    final store = TaskStore.instance;
    await store.load();
    final db = AppDatabase.instance;
    final persons = await db.allPersons();
    final events = await db.allFamilyEvents();
    final ledger = <LedgerEntry>[];
    for (final e in events) {
      ledger.addAll(await db.ledgerForEvent(e.id));
    }
    final byCal = <String, List<CalendarTask>>{};
    for (final t in store.all) {
      final cal = (t.toJson()['calendar'] as String?) ?? 'work';
      byCal.putIfAbsent(cal, () => []).add(t);
    }
    for (final l in byCal.values) {
      l.sort((a, b) => b.date.compareTo(a.date));
    }
    if (!mounted) return;
    setState(() {
      _tasks = byCal;
      _persons = persons;
      _events = events;
      _ledger = ledger;
      _loading = false;
    });
  }

  void _toast(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _export() async {
    try {
      final uri = await BackupService.exportToFile();
      if (uri != null) _toast('Đã lưu file sao lưu');
    } catch (e) {
      _toast('Không lưu được: $e');
    }
  }

  Future<void> _share(BuildContext btn) async {
    final box = btn.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      await BackupService.share(origin: origin);
    } catch (e) {
      _toast('Không chia sẻ được: $e');
    }
  }

  Future<void> _import() async {
    BackupData? data;
    try {
      data = await BackupService.pick();
    } on FormatException catch (e) {
      _toast(e.message);
      return;
    } catch (e) {
      _toast('Không đọc được file: $e');
      return;
    }
    if (data == null || !mounted) return;
    final d = data;
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập dữ liệu'),
        content: Text(
          'File có ${d.tasks.length} công việc/sự kiện, ${d.persons} người thân, '
          '${d.familyEvents} sự kiện gia đình, ${d.ledger} khoản tiền.\n\n'
          'Gộp: giữ dữ liệu hiện có, thêm hoặc cập nhật theo file.\n'
          'Thay thế: xoá hết dữ liệu hiện có rồi nhập từ file.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'replace'),
            child: Text('Thay thế', style: TextStyle(color: AppColors.bad)),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'merge'), child: const Text('Gộp')),
        ],
      ),
    );
    if (mode == null) return;
    setState(() => _loading = true);
    try {
      await BackupService.restore(d, replace: mode == 'replace');
      _toast('Đã nhập dữ liệu');
    } catch (e) {
      _toast('Nhập lỗi: $e');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dữ liệu đã nhập'),
        actions: [
          IconButton(tooltip: 'Nhập từ file JSON', icon: const Icon(Icons.file_download_outlined), onPressed: _import),
          IconButton(tooltip: 'Xuất ra file JSON', icon: const Icon(Icons.save_alt), onPressed: _export),
          Builder(
            builder: (btn) => IconButton(
              tooltip: 'Chia sẻ file sao lưu',
              icon: const Icon(Icons.ios_share),
              onPressed: () => _share(btn),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  for (final c in _calendars) ...[
                    _calendarGroup(c.$1, c.$2, c.$3, c.$4),
                    const SizedBox(height: 12),
                  ],
                  _backupNote(),
                ],
              ),
            ),
    );
  }

  Widget _calendarGroup(String id, String name, IconData icon, Color color) {
    final tasks = _tasks[id] ?? const <CalendarTask>[];
    final isFamily = id == 'family';
    final total = tasks.length + (isFamily ? _persons.length + _events.length + _ledger.length : 0);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: total > 0,
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: .15),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(name, style: AppText.bodyStrong),
          subtitle: Text('$total mục', style: AppText.caption),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          children: total == 0
              ? [_empty('Chưa có dữ liệu')]
              : [
                  if (isFamily) ...[
                    _subGroup('Người thân', _persons.length, _persons.map(_personTile).toList()),
                    _subGroup('Sự kiện gia đình', _events.length, _familyEventTiles()),
                    if (_ledger.isNotEmpty) _subGroup('Sổ tiền mừng / phúng', _ledger.length, _ledgerTiles()),
                  ],
                  if (tasks.isNotEmpty)
                    isFamily
                        ? _subGroup('Công việc', tasks.length, _taskTiles(tasks, color))
                        : Column(children: _taskTiles(tasks, color)),
                ],
        ),
      ),
    );
  }

  Widget _subGroup(String title, int count, List<Widget> children) => ExpansionTile(
        title: Text('$title ($count)', style: AppText.sans(size: 14, weight: FontWeight.w700)),
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: const EdgeInsets.only(left: 8),
        children: children.isEmpty ? [_empty('Trống')] : children,
      );

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(text, style: AppText.caption),
      );

  Widget _monthHeader(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
        child: Text(text, style: AppText.sans(size: 12, weight: FontWeight.w700, color: AppColors.inkMuted)),
      );

  List<Widget> _taskTiles(List<CalendarTask> tasks, Color color) {
    final out = <Widget>[];
    String? month;
    for (final t in tasks) {
      final m = 'Tháng ${t.date.month}/${t.date.year}';
      if (m != month) {
        out.add(_monthHeader(m));
        month = m;
      }
      final detail = [t.note, t.location].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
      out.add(_item(
        icon: t.type == TaskType.event ? Icons.event : Icons.check_circle_outline,
        color: t.color != null ? Color(t.color!) : color,
        time: _dmy(t.date),
        title: t.title,
        detail: detail,
        kind: t.type == TaskType.event ? 'Sự kiện' : 'Công việc',
      ));
    }
    return out;
  }

  List<Widget> _familyEventTiles() {
    final year = DateTime.now().year;
    final sorted = List.of(_events)
      ..sort((a, b) {
        final da = a.solarDateInYear(year), db = b.solarDateInYear(year);
        if (da == null || db == null) return da == null ? 1 : -1;
        return da.compareTo(db);
      });
    return sorted.map((e) {
      final lunar = e.dateCalType == 'lunar';
      final base = '${_two(e.dateDay)}/${_two(e.dateMonth)}${e.dateYear != null ? '/${e.dateYear}' : ''}';
      final solar = e.solarDateInYear(e.dateYear ?? year);
      final time = lunar
          ? '$base âm lịch${e.dateLeap ? ' (nhuận)' : ''}${solar != null ? ' · ${_dmy(solar)}' : ''}'
          : base;
      final detail = [
        if (e.repeatYearly) 'Hằng năm',
        if (e.timeHour != null) '${_two(e.timeHour!)}:${_two(e.timeMinute ?? 0)}',
        e.location,
        e.note,
      ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
      return _item(icon: e.type.icon, color: e.type.color, time: time, title: e.title, detail: detail, kind: e.type.nameVi);
    }).toList();
  }

  Widget _personTile(Person p) {
    String? date(String? cal, int? d, int? m, int? y, bool leap, String label) {
      if (d == null || m == null) return null;
      return '$label ${_two(d)}/${_two(m)}${y != null ? '/$y' : ''}${cal == 'lunar' ? ' âm${leap ? ' nhuận' : ''}' : ''}';
    }

    final detail = [
      p.saintName,
      p.dharmaName,
      date(p.birthCalType, p.birthDay, p.birthMonth, p.birthYear, p.birthLeap, 'Sinh'),
      date(p.deathCalType, p.deathDay, p.deathMonth, p.deathYear, p.deathLeap, 'Mất'),
      p.note,
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' · ');
    return _item(icon: Icons.person_outline, color: AppColors.primaryDark, time: p.relation, title: p.name, detail: detail, kind: 'Người thân');
  }

  List<Widget> _ledgerTiles() {
    final titles = {for (final e in _events) e.id: e.title};
    return _ledger.map((l) {
      final given = l.direction == 'given';
      return _item(
        icon: given ? Icons.north_east : Icons.south_west,
        color: given ? AppColors.bad : AppColors.good,
        time: titles[l.eventId] ?? '',
        title: '${l.personName} · ${l.amount.toStringAsFixed(0)}đ',
        detail: l.note ?? '',
        kind: given ? 'Đã mừng' : 'Nhận',
      );
    }).toList();
  }

  Widget _item({
    required IconData icon,
    required Color color,
    required String time,
    required String title,
    required String detail,
    required String kind,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.sans(size: 14, weight: FontWeight.w700)),
                if (time.isNotEmpty) Text(time, style: AppText.caption),
                if (detail.isNotEmpty)
                  Text(detail, style: AppText.sans(size: 12.5, color: AppColors.inkSoft), maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(6)),
            child: Text(kind, style: AppText.sans(size: 10.5, weight: FontWeight.w600, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _backupNote() => AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.inkMuted),
                const SizedBox(width: 8),
                Text('Sao lưu', style: AppText.bodyStrong),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'App tự lưu bản mới nhất "${BackupService.autoFileName}" trong thư mục của app '
              '(iPhone: app Tệp › Trên iPhone › Sắp Tết). Thư mục này bị xoá khi gỡ app, '
              'vì vậy hãy bấm "Xuất ra file" để lưu vào Tài liệu, Google Drive hoặc iCloud Drive. '
              'Cài lại app thì bấm "Nhập từ file" để khôi phục.',
              style: AppText.caption,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(onPressed: _export, icon: const Icon(Icons.save_alt, size: 18), label: const Text('Xuất ra file')),
                OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.file_download_outlined, size: 18), label: const Text('Nhập từ file')),
              ],
            ),
          ],
        ),
      );
}
