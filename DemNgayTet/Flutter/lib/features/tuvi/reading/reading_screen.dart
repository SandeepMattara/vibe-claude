import 'package:flutter/material.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/tuvi_models.dart';
import '../data/tuvi_session.dart';
import '../engine/chart_source.dart';
import '../engine/tuvi_engine.dart';
import '../engine/tuvi_export.dart';
import '../spouse/relationship_panel.dart';
import '../widgets/birth_form.dart';
import '../widgets/tuvi_widgets.dart';
import 'reading_widgets.dart';

/// Chủ đề theo đúng thứ tự tab của web (home.html `#readingTabs`).
const readingTopics = [
  ('overview', 'Tổng quan'), ('character', 'Tính cách'), ('career', 'Sự nghiệp'), ('finance', 'Tài chính'),
  ('love', 'Tình duyên'), ('marriage', 'Hôn nhân'), ('family', 'Gia đình'), ('wellness', 'Phúc thọ'),
  ('property', 'Điền sản'), ('social', 'Quan hệ'), ('travel', 'Thiên di'), ('children', 'Con cái'),
  ('bazi', '☷ Luận riêng Bát Tự · 14 chủ đề'), ('allpalaces', '☯ Luận đủ 12 cung Tử Vi'),
  ('familycompare', '♡ Kết hợp lá số người thân'),
];

/// Trang "Luận giải chi tiết" (home.html `#readings`; app.js `renderReading`,
/// auto-reading.js `renderAutoReading`, kỳ vận `#forecastGo`). Không có phần hỏi AI: app không dùng LLM.
class ReadingScreen extends StatefulWidget {
  const ReadingScreen({super.key});

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  final _session = TuViSession.instance;
  final _engine = TuViEngine.instance;
  final _selection = <String, String>{};
  final _keys = <int, GlobalKey>{};
  Future<Json>? _future;
  String _futureKey = '';
  String _forecastMsg = '';
  bool _forecastBusy = false;
  int _forecastReq = 0;

  @override
  void initState() {
    super.initState();
    _session.addListener(_changed);
  }

  @override
  void dispose() {
    _session.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<Json> _reading(Json result) {
    final topic = _session.activeTopic;
    final sel = _selection[topic];
    final key = '${result['checksum']}|$topic|$sel|${_session.forecastYear}';
    if (key != _futureKey) {
      _futureKey = key;
      _keys.clear();
      _future = _engine.reading(result, topic, selected: sel, referenceYear: _session.forecastYear).then((v) {
        _session.autoReadings['${v['key']}'] = '${v['text']}';
        return v;
      });
    }
    return _future!;
  }

  void _setTopic(String t) {
    _session.setTopic(t);
    _refreshForecast();
  }

  // refreshForecast của app.js: đổi chủ đề thì luận kỳ vận lại theo chủ đề mới.
  Future<void> _refreshForecast() async {
    final f = _session.forecast, r = _session.result;
    if (f == null || r == null) return;
    try {
      final out = await _engine.forecast(r, (f['details'] as Map).cast<String, dynamic>(), _session.activeTopic, '${f['date']}');
      _session.setForecast({...out, 'details': f['details'], 'date': f['date']});
    } catch (_) {}
  }

  Future<void> _goForecast() async {
    final r = _session.result, input = _session.input;
    if (r == null || input == null) return;
    final y = _session.forecastYear, m = _session.forecastMonth, d = _session.forecastDay;
    if (y == null || m == null || d == null) return setState(() => _forecastMsg = 'Hãy chọn đủ năm, tháng và ngày.');
    final check = DateTime.utc(y, m, d);
    if (check.year != y || check.month != m || check.day != d) return setState(() => _forecastMsg = 'Ngày vận hạn không hợp lệ, hãy chọn lại.');
    final date = '$y-${pad2(m)}-${pad2(d)}';
    final req = ++_forecastReq, gen = _session.generation;
    setState(() {
      _forecastBusy = true;
      _forecastMsg = 'Đang tính Đại hạn, Lưu niên, Lưu nguyệt và Lưu nhật tại $date…';
    });
    try {
      final x = await ChartSource.instance.compute(input.withForecast(date));
      if (req != _forecastReq || gen != _session.generation) return;
      if (x['checksum'] != r['checksum']) throw TuViException('Lá số gốc đã thay đổi khi tra vận hạn; kết quả kỳ vận không được sử dụng.');
      final h = x['horoscope'];
      if (h is Map && h['error'] != null) throw TuViException('${h['error']}');
      if (h is! Map || h['scopes'] == null) throw TuViException('Bộ máy chưa trả cấu trúc vận hạn theo từng kỳ.');
      final details = h.cast<String, dynamic>();
      final out = await _engine.forecast(r, details, _session.activeTopic, date);
      _session.setForecast({...out, 'details': details, 'date': date});
      if (mounted) setState(() => _forecastMsg = '');
    } catch (e) {
      if (req == _forecastReq && mounted) setState(() => _forecastMsg = 'Không thể tra kỳ vận: ${e is TuViException ? e.message : e}');
    } finally {
      if (req == _forecastReq && mounted) setState(() => _forecastBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _session.result;
    if (result == null) {
      return AppPage(title: 'Luận giải', reading: true, children: [
        TuViEmptyState(
          title: 'Cần lập lá số trước',
          buttonLabel: 'Nhập thông tin sinh',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthFormScreen())),
        ),
      ]);
    }
    final wide = Responsive.isWide(context);
    final topic = _session.activeTopic;
    final main = TuViPanel(
      title: readingTopics.firstWhere((t) => t.$1 == topic, orElse: () => readingTopics.first).$2.replaceAll(RegExp(r'^[☷☯♡] '), ''),
      icon: '✦',
      children: [topic == 'familycompare' ? const RelationshipPanel() : _readingBody(result)],
    );
    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _forecastPanel(),
      const SizedBox(height: 16),
      _completion(context),
    ]);
    return Scaffold(
      appBar: AppBar(title: const Text('Luận giải')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 16, bottom: 40),
          child: ContentFrame(
            maxWidth: wide ? 1300 : Responsive.readingWidth,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PageIntro(
                eyebrow: 'Luận theo lá số đã lập',
                title: 'Luận giải chi tiết',
                description: 'Bài luận nối các cung, sao và Tứ Hóa của lá số đã lập. Đọc nhận định cùng điều kiện đi kèm và hoàn cảnh thực tế.',
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ChoiceBar<String>(value: topic, options: readingTopics, onChanged: _setTopic),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(topic == 'familycompare' ? 'Chọn hai thành viên và đúng quan hệ để đọc kết hợp' : 'Bài luận theo lá số của bạn · Chọn chủ đề để xem', style: AppText.caption),
              ),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: main),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: side),
                ])
              else ...[main, const SizedBox(height: 16), side],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _readingBody(Json result) {
    return FutureBuilder<Json>(
      future: _reading(result),
      builder: (context, snap) {
        if (snap.hasError) {
          final e = snap.error;
          return ErrorRetry(message: e is TuViException ? e.message : '$e', onRetry: () => setState(() => _futureKey = ''));
        }
        if (!snap.hasData) return const TuViBusy('Đang luận theo lá số…');
        final v = snap.data!, reading = (v['reading'] as Map).cast<String, dynamic>();
        final sections = maps(reading['readerSections']);
        final options = maps(v['options']);
        final archive = [...maps(reading['analysis']), ...maps(reading['sections']), ...maps(reading['technical'])];
        for (var i = 0; i < sections.length; i++) {
          _keys.putIfAbsent(i, GlobalKey.new);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Bài luận riêng từ lá số đã xác nhận · Đọc theo từng chủ đề, mở căn cứ bên dưới khi cần.', style: AppText.caption),
          if (options.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final o in options)
                ChoiceChip(
                  label: Text('${o['label']}'),
                  selected: o['id'] == v['selected'],
                  showCheckmark: false,
                  selectedColor: AppColors.primary,
                  labelStyle: AppText.sans(size: 13, weight: FontWeight.w600, color: o['id'] == v['selected'] ? AppColors.onPrimary : AppColors.inkSoft),
                  onSelected: (_) => setState(() => _selection[_session.activeTopic] = '${o['id']}'),
                ),
            ]),
          ],
          if (v['group'] != '') ...[const SizedBox(height: 12), Text('${reading['title']}', style: AppText.h2)],
          if (sections.length > 2) ...[
            const SizedBox(height: 12),
            TuViDetails(summary: 'Mục lục bài luận', initiallyExpanded: Responsive.isTablet(context), children: [
              for (var i = 0; i < sections.length; i++)
                InkWell(
                  onTap: () {
                    final c = _keys[i]?.currentContext;
                    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), alignment: .05);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('${pad2(i + 1)}. ${sections[i]['title']}', style: AppText.sans(size: 14, weight: FontWeight.w600)),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          if (sections.isEmpty)
            Text(_session.activeTopic == 'bazi' ? 'Chưa đủ ngày giờ sinh đã xác nhận để đọc Bát Tự. Hãy bổ sung thông tin sinh nếu muốn xem phần này.' : 'Chưa có đủ dữ liệu để luận phần này.',
                style: AppText.body),
          for (var i = 0; i < sections.length; i++)
            Padding(key: _keys[i], padding: const EdgeInsets.only(bottom: 18), child: ReadingSection(section: sections[i], number: i + 1)),
          TuViDetails(summary: 'Đối chiếu toàn bộ bài luận và phép tính gốc', children: [
            for (final o in archive) Padding(padding: const EdgeInsets.only(bottom: 12), child: ReadingSection(section: o)),
          ]),
          if ('${reading['notice'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 12), DisclaimerNote('${reading['notice']}')],
        ]);
      },
    );
  }

  Widget _forecastPanel() {
    final f = _session.forecast;
    List<PickOption<int>> range(int a, int b) => [for (var n = a; n <= b; n++) PickOption(n, '$n')];
    void set({int? y, int? m, int? d}) {
      _forecastReq++;
      _session.setForecastDate(year: y, month: m, day: d);
      setState(() => _forecastMsg = 'Ngày đã đổi. Bấm Tra vận hạn để xem đúng mốc mới.');
    }

    return TuViPanel(title: 'Chọn năm, tháng và ngày', icon: '▦', children: [
      Text('Đại hạn, Lưu niên, Lưu nguyệt và Lưu nhật tính tại ngày được chọn. Không lấy ngày 15 để đại diện cho cả tháng.', style: AppText.caption),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: PickField<int>(label: 'Năm', value: _session.forecastYear, options: range(1900, 2100), allowClear: true, onChanged: (v) => set(y: v, m: _session.forecastMonth, d: _session.forecastDay))),
        const SizedBox(width: 8),
        Expanded(child: PickField<int>(label: 'Tháng', value: _session.forecastMonth, options: range(1, 12), allowClear: true, onChanged: (v) => set(y: _session.forecastYear, m: v, d: _session.forecastDay))),
        const SizedBox(width: 8),
        Expanded(
          child: PickField<int>(
            label: 'Ngày',
            value: _session.forecastDay,
            options: [for (var n = 1; n <= 31; n++) PickOption(n, pad2(n))],
            allowClear: true,
            onChanged: (v) => set(y: _session.forecastYear, m: _session.forecastMonth, d: v),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      PrimaryButton(label: 'Tra vận hạn', loading: _forecastBusy, onPressed: _goForecast),
      if (_forecastMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_forecastMsg, style: AppText.sans(size: 14, color: AppColors.inkSoft))),
      if (f != null && _forecastMsg.isEmpty) ...[const SizedBox(height: 14), _ForecastView(data: f)],
    ]);
  }

  Widget _completion(BuildContext context) {
    return TuViPanel(title: 'Hoàn tất luận giải', children: [
      Text('Không cần đăng nhập. Lá số và bài luận được tính ngay trên máy; hãy xuất bản luận giải nếu muốn giữ hoặc gửi đi.', style: AppText.body),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Builder(builder: (c) => PrimaryButton(label: 'Tải luận giải TXT', icon: Icons.description_outlined, onPressed: () => _share(c, TuViExport.shareText))),
        Builder(builder: (c) => GhostButton(label: 'JSON đối chiếu', icon: Icons.data_object, onPressed: () => _share(c, TuViExport.shareJson))),
      ]),
      const SourceLine('Cùng thông tin sinh và cùng phiên bản quy tắc phải cho cùng lá số và nội dung luận giải. Ảnh lá số PNG: xuất ở trang Lá số.'),
    ]);
  }

  Future<void> _share(BuildContext c, Future<void> Function(BuildContext) job) async {
    try {
      await job(c);
    } catch (e) {
      if (c.mounted) tuviToast(c, e is TuViException ? e.message : 'Không xuất được tệp: $e');
    }
  }
}

/// Hiển thị kỳ vận — `renderForecast` (fortune-ui.js) bằng widget.
class _ForecastView extends StatelessWidget {
  const _ForecastView({required this.data});

  final Json data;

  static const _vni = {'decadal': 'Đại hạn 10 năm', 'yearly': 'Lưu niên', 'monthly': 'Lưu nguyệt', 'daily': 'Lưu nhật'};

  @override
  Widget build(BuildContext context) {
    final report = (data['report'] as Map?) ?? const {}, essay = (report['essay'] as Map?) ?? const {};
    final h = (data['details'] as Map?) ?? const {}, trace = (data['trace'] as Map?) ?? const {};
    final scopes = (h['scopes'] as Map?) ?? const {};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DisclaimerNote('Vận hạn ứng với ${h['solarDate']} (${h['lunarDate']}). Tuổi mụ: ${(h['age'] as Map?)?['nominalAge'] ?? 'Không có dữ liệu'}.'),
      if ('${report['scopeNote'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 8), DisclaimerNote('${report['scopeNote']}')],
      const SizedBox(height: 12),
      const Eyebrow('Luận kỳ vận theo lá số'),
      const SizedBox(height: 4),
      Text('${essay['title']} · ${essay['date']}', style: AppText.h3),
      const SizedBox(height: 10),
      for (final (i, part) in maps(essay['scopes']).indexed) ...[
        ReadingSection(section: {'title': part['title'], 'paragraphs': part['paragraphs']}, number: i + 1),
        const SizedBox(height: 8),
      ],
      if ('${essay['bazi'] ?? ''}'.isNotEmpty) DisclaimerNote('Đối chiếu Bát Tự: ${essay['bazi']}'),
      if ('${essay['notice'] ?? ''}'.isNotEmpty) SourceLine('${essay['notice']}'),
      const SizedBox(height: 10),
      TuViDetails(summary: 'Bảng sao và Tứ Hóa theo từng kỳ vận', children: [
        for (final key in _vni.keys)
          if (scopes[key] is Map)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${_vni[key]}', style: AppText.sans(size: 14.5, weight: FontWeight.w700, color: AppColors.primaryDark)),
                Builder(builder: (_) {
                  final p = scopes[key] as Map;
                  final stars = maps(p['transitStars']);
                  final total = stars.fold<int>(0, (n, x) => n + ((x['stars'] as List?)?.length ?? 0));
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${p['name']} — ${p['heavenlyStem']} ${p['earthlyBranch']}${p['natalPalace'] is Map ? ' · ở cung gốc ${(p['natalPalace'] as Map)['name']}' : ''}', style: AppText.body),
                    Text('Tứ Hóa: ${strings(p['mutagen']).isEmpty ? 'Thư viện không trả giá trị' : strings(p['mutagen']).join(' · ')} (tên các sao hóa theo thứ tự thư viện)', style: AppText.body),
                    Text('Lưu diệu: $total sao, xem theo từng cung', style: AppText.body),
                    for (final row in stars)
                      Text('• ${row['natalPalace']}: ${maps(row['stars']).map((x) => '${x['name']}${'${x['mutagen'] ?? ''}'.isEmpty ? '' : ' [${x['mutagen']}]'}').join(' · ')}', style: AppText.caption),
                  ]);
                }),
              ]),
            ),
      ]),
      const SizedBox(height: 8),
      TuViDetails(summary: 'Cách tính và dấu vết đối chiếu vận hạn', children: [
        Text('Dấu vết ${trace['title'] ?? ''}', style: AppText.sans(size: 14.5, weight: FontWeight.w700)),
        for (final s in strings(trace['signals'])) Text('• $s', style: AppText.body),
        for (final s in strings(trace['trace'])) Text(s, style: AppText.caption),
        if ('${trace['bazi'] ?? ''}'.isNotEmpty) Text('${trace['bazi']}', style: AppText.body),
      ]),
    ]);
  }
}
