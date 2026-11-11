import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/tuvi_models.dart';
import '../data/tuvi_session.dart';
import '../engine/chart_source.dart';
import '../engine/tuvi_engine.dart';
import '../engine/tuvi_export.dart';
import '../reading/reading_widgets.dart';
import '../widgets/tuvi_widgets.dart';

/// "Kết hợp lá số người thân" — relationship-ui.js (`initRelationshipUI`) dựng bằng widget.
/// Thành viên chỉ giữ trong phiên (tối đa 8), bài đọc do `makeRelationshipReading` gốc tạo.
class RelationshipPanel extends StatefulWidget {
  const RelationshipPanel({super.key, this.initialRelation = 'spouse'});

  final String initialRelation;

  @override
  State<RelationshipPanel> createState() => _RelationshipPanelState();
}

class _RelationshipPanelState extends State<RelationshipPanel> {
  final _session = TuViSession.instance;
  final _engine = TuViEngine.instance;
  Map<String, String> _relations = const {};
  String? _a, _b;
  late String _relation = widget.initialRelation;
  String _status = '';
  Json? _report;
  bool _loading = false;
  int _serial = 0;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSession);
    _init();
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    super.dispose();
  }

  void _onSession() {
    if (!mounted) return;
    final ids = _session.members.map((m) => m.id).toSet();
    if (!ids.contains(_a)) _a = _session.members.firstOrNull?.id;
    if (!ids.contains(_b)) _b = _session.members.length > 1 ? _session.members[1].id : _session.members.firstOrNull?.id;
    _render();
  }

  Future<void> _init() async {
    try {
      final meta = await _engine.meta();
      _relations = ((meta['relationships'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v'));
      // Web: mở mục này lần đầu thì tự giữ lá số đang xem.
      if (_session.members.isEmpty && _session.result != null) await _keepCurrent(quiet: true);
    } catch (e) {
      _status = '$e';
    }
    _onSession();
  }

  Future<void> _keepCurrent({bool quiet = false}) async {
    final r = _session.result;
    if (r == null) {
      setState(() => _status = 'Hãy lập lá số ở trang Tử Vi trước.');
      return;
    }
    await _add(r, '${(r['birth'] as Map?)?['name'] ?? ''}', quiet: quiet);
  }

  Future<void> _add(Json result, String label, {bool quiet = false}) async {
    if (_session.members.length >= TuViSession.maxMembers) {
      setState(() => _status = 'Phiên này hỗ trợ tối đa 8 thành viên. Bỏ một thành viên trước khi thêm người mới.');
      return;
    }
    try {
      final chart = await _engine.confirmedChart(result);
      final m = _session.addMember(chart, label, 'Lá số từ thông tin sinh');
      if (_a == null) {
        _a = m.id;
      } else {
        _b = m.id;
      }
      if (!quiet && mounted) setState(() => _status = 'Đã thêm thành viên trong phiên này.');
    } catch (e) {
      if (mounted) setState(() => _status = e is TuViException ? e.message : '$e');
    }
  }

  Future<void> _render() async {
    final serial = ++_serial;
    final a = _session.members.where((m) => m.id == _a).firstOrNull, b = _session.members.where((m) => m.id == _b).firstOrNull;
    if (_session.members.length < 2 || a == null || b == null || a.id == b.id) {
      setState(() => _report = null);
      return;
    }
    setState(() => _loading = true);
    try {
      final out = await _engine.relationship(a.chart, b.chart, _relation);
      if (serial != _serial || !mounted) return;
      setState(() => _report = out);
    } catch (e) {
      if (serial == _serial && mounted) setState(() => _report = {'error': e is TuViException ? e.message : '$e'});
    } finally {
      if (serial == _serial && mounted) setState(() => _loading = false);
    }
  }

  Future<void> _share(BuildContext context) async {
    final origin = TuViExport.originOf(context);
    final a = _session.members.firstWhere((m) => m.id == _a), b = _session.members.firstWhere((m) => m.id == _b);
    final text = ['NGƯỜI A: ${a.label}', 'NGƯỜI B: ${b.label}', '', '${_report?['text'] ?? ''}'].join('\n');
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ket-hop-la-so-$_relation.txt');
    await file.writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(text)], flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/plain')], sharePositionOrigin: origin));
  }

  Future<void> _addByForm() async {
    final added = await showModalBottomSheet<(Json, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const _MemberForm(),
    );
    if (added != null) await _add(added.$1, added.$2);
  }

  @override
  Widget build(BuildContext context) {
    final members = _session.members;
    final a = members.where((m) => m.id == _a).firstOrNull, b = members.where((m) => m.id == _b).firstOrNull;
    final options = [for (final m in members) PickOption(m.id, m.label)];
    final report = _report?['report'] as Map?;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Giữ lá số của từng thành viên trong phiên này, chọn hai người và quan hệ để đọc cùng. Lá số gốc của mỗi người vẫn được giữ riêng.', style: AppText.body),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        GhostButton(label: '＋ Giữ lá số đang xem', onPressed: () => _keepCurrent()),
        GhostButton(label: 'Thêm thành viên bằng ngày giờ sinh', icon: Icons.person_add_alt, onPressed: _addByForm),
      ]),
      if (_status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status, style: AppText.sans(size: 13.5, color: AppColors.inkSoft))),
      const SizedBox(height: 10),
      for (final m in members)
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(color: AppColors.surfaceWarm, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.line)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.label, style: AppText.sans(size: 14.5, weight: FontWeight.w700)),
                Text(m.sourceLabel, style: AppText.caption),
              ]),
            ),
            TextButton(onPressed: () => _session.removeMember(m.id), child: const Text('Bỏ khỏi phiên')),
          ]),
        ),
      const SizedBox(height: 8),
      LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth >= 600 ? (box.maxWidth - 20) / 3 : box.maxWidth;
        return Wrap(spacing: 10, runSpacing: 12, children: [
          SizedBox(width: w, child: PickField<String>(label: 'Người A', value: _a, options: options, enabled: members.isNotEmpty, onChanged: (v) { _a = v; _render(); })),
          SizedBox(width: w, child: PickField<String>(label: 'Người B', value: _b, options: options, enabled: members.isNotEmpty, onChanged: (v) { _b = v; _render(); })),
          SizedBox(
            width: w,
            child: PickField<String>(
              label: 'Người B là ai của người A?',
              value: _relation,
              options: [for (final e in _relations.entries) PickOption(e.key, e.value)],
              onChanged: (v) {
                _relation = v ?? _relation;
                _render();
              },
            ),
          ),
        ]);
      }),
      const SizedBox(height: 14),
      if (members.length < 2 || a == null || b == null)
        Text('Thêm ít nhất hai thành viên để đọc kết hợp. Bạn có thể giữ lá số đang xem hoặc lập thêm bằng ngày giờ sinh.', style: AppText.body)
      else if (a.id == b.id)
        Text('Chọn hai thành viên khác nhau. Hai người có cùng ngày giờ sinh vẫn cần được thêm thành hai thành viên riêng.', style: AppText.body)
      else if (_loading && report == null)
        const TuViBusy('Đang đọc hai lá số…')
      else if (_report?['error'] != null)
        Text('${_report!['error']}', style: AppText.body)
      else if (report != null) ...[
        Text('Người A: ${a.label} · Người B: ${b.label} · Quan hệ: ${_report?['label'] ?? ''}', style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.primaryDark)),
        const SizedBox(height: 8),
        Builder(builder: (c) => Align(alignment: Alignment.centerLeft, child: GhostButton(label: 'Chia sẻ bài kết hợp TXT', icon: Icons.ios_share, onPressed: () => _share(c)))),
        const SizedBox(height: 14),
        for (final s in maps(report['sections'])) ...[
          Text('${s['title']}', style: AppText.h3),
          const SizedBox(height: 6),
          for (final p in strings(s['paragraphs'])) ReadingParagraph(p),
          if (strings(s['evidence']).isNotEmpty)
            TuViDetails(summary: 'Căn cứ của hai lá số', children: [
              for (final e in strings(s['evidence'])) Text('• $e', style: AppText.sans(size: 13, color: AppColors.inkSoft, height: 1.45)),
            ]),
          const SizedBox(height: 16),
        ],
        TuViDetails(summary: 'Phương pháp và nguồn', children: [
          for (final src in maps(report['sources']))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: () => openSource('${src['url']}'), child: Text('${src['name']}')),
            ),
        ]),
      ],
    ]);
  }
}

/// Biểu mẫu "Thêm thành viên bằng ngày giờ sinh" (dương lịch, 00–22 giờ) của relationship-ui.js.
class _MemberForm extends StatefulWidget {
  const _MemberForm();

  @override
  State<_MemberForm> createState() => _MemberFormState();
}

class _MemberFormState extends State<_MemberForm> {
  final _name = TextEditingController();
  int? _day, _month, _year, _hour, _minute;
  String? _gender;
  bool _consent = false, _busy = false;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_day == null || _month == null || _year == null || _hour == null || _minute == null || _gender == null || !_consent) {
      setState(() => _error = 'Hãy điền đủ ngày sinh, giờ, phút, giới tính và đánh dấu xác nhận.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final input = BirthInput(day: _day!, month: _month!, year: _year!, hour: _hour!, minute: _minute!, gender: _gender!);
      final chart = await ChartSource.instance.compute(input);
      if (mounted) Navigator.pop(context, (chart, _name.text.trim()));
    } catch (e) {
      if (mounted) setState(() => _error = e is TuViException ? e.message : '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    List<PickOption<int>> range(int a, int b, {String suffix = '', bool pad = false}) =>
        [for (var n = a; n <= b; n++) PickOption(n, '${pad ? pad2(n) : n}$suffix')];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Thêm thành viên bằng ngày giờ sinh', style: AppText.h3),
          const SizedBox(height: 14),
          TextField(controller: _name, maxLength: 50, decoration: tuviInputDecoration('Tên gọi (không bắt buộc)', hint: 'Ví dụ: Mẹ, Anh Hai').copyWith(counterText: '')),
          const SizedBox(height: 12),
          Text('Ngày sinh dương lịch', style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.inkSoft)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: PickField<int>(label: 'Ngày', value: _day, options: range(1, birthDayLimit('solar', _year, _month)), onChanged: (v) => setState(() => _day = v))),
            const SizedBox(width: 8),
            Expanded(child: PickField<int>(label: 'Tháng', value: _month, options: range(1, 12), onChanged: (v) => setState(() { _month = v; if ((_day ?? 0) > birthDayLimit('solar', _year, _month)) _day = null; }))),
            const SizedBox(width: 8),
            Expanded(child: PickField<int>(label: 'Năm', value: _year, options: range(1900, 2100).reversed.toList(), onChanged: (v) => setState(() { _year = v; if ((_day ?? 0) > birthDayLimit('solar', _year, _month)) _day = null; }))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: PickField<int>(label: 'Giờ sinh (hỗ trợ 00–22 giờ)', value: _hour, options: range(0, 22, suffix: ' giờ', pad: true), onChanged: (v) => setState(() => _hour = v))),
            const SizedBox(width: 8),
            Expanded(child: PickField<int>(label: 'Phút sinh', value: _minute, options: range(0, 59, suffix: ' phút', pad: true), onChanged: (v) => setState(() => _minute = v))),
          ]),
          const SizedBox(height: 12),
          PickField<String>(label: 'Giới tính để lập lá số', value: _gender, options: const [PickOption('female', 'Nữ'), PickOption('male', 'Nam')], onChanged: (v) => setState(() => _gender = v)),
          CheckboxListTile(
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('Giờ đã nhập là giờ Việt Nam (UTC+7). Chỉ nhập thông tin bạn có quyền sử dụng.', style: AppText.sans(size: 14)),
          ),
          Text('Lá số được tính ngay trên máy. Tên gọi chỉ dùng trong phiên; nhóm thành viên không được lưu sau khi đóng app.', style: AppText.caption),
          if (_error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error, style: AppText.sans(size: 13.5, color: AppColors.bad))),
          const SizedBox(height: 14),
          PrimaryButton(label: 'Lập và thêm lá số', loading: _busy, expand: true, onPressed: _submit),
        ]),
      ),
    );
  }
}
