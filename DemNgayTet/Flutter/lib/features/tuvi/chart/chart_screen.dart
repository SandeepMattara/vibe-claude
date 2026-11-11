import 'package:flutter/material.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/tuvi_models.dart';
import '../data/tuvi_session.dart';
import '../engine/chart_source.dart';
import '../engine/tuvi_export.dart';
import '../reading/reading_screen.dart';
import '../widgets/birth_form.dart';
import '../widgets/tuvi_widgets.dart';
import 'bazi_table.dart';
import 'palace_grid.dart';

/// Trang "Lá số Tử Vi & Bát Tự" (home.html `#chart`; app.js `renderChart`, `chartLayout`,
/// `showPalace`, `baziLayout`, `MOBILE_PALACE_ORDER`).
class ChartScreen extends StatefulWidget {
  const ChartScreen({super.key});

  @override
  State<ChartScreen> createState() => _ChartScreenState();
}

enum _View { overview, palace, full }

class _ChartScreenState extends State<ChartScreen> {
  final _session = TuViSession.instance;
  final _pngKey = GlobalKey();
  String? _selected;
  String? _checksum;
  _View _view = _View.overview;

  void _sync() {
    // Lá số mới thì chọn lại cung Mệnh như web.
    if (_checksum != _session.checksum) {
      _checksum = _session.checksum;
      final menh = findPalaceByKey(_session.result, 'menh') ?? palacesOf(_session.result).firstOrNull;
      _selected = menh == null ? null : positionKey(menh);
    }
  }

  Json? get _palace => palacesOf(_session.result).where((p) => positionKey(p) == _selected).firstOrNull;

  void _select(Json p, {bool reader = false}) => setState(() {
        _selected = positionKey(p);
        if (reader) _view = _View.palace;
      });

  void _step(int delta) {
    final list = orderedMobilePalaces(_session.result);
    if (list.isEmpty) return;
    final i = list.indexWhere((p) => positionKey(p) == _selected);
    _select(list[(i + delta + list.length) % list.length]);
  }

  Future<void> _run(BuildContext context, Future<void> Function() job) async {
    try {
      await job();
    } catch (e) {
      if (context.mounted) tuviToast(context, e is TuViException ? e.message : 'Không xuất được tệp: $e');
    }
  }

  void _openReading(String topic) {
    _session.setTopic(topic);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReadingScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final result = _session.result;
        if (result == null) {
          return AppPage(title: 'Lá số', reading: true, children: [
            TuViEmptyState(
              title: 'Chưa có lá số',
              message: 'Chọn “Lập lá số” và nhập thông tin sinh để tính bằng iztro và lunar-javascript.',
              buttonLabel: 'Lập lá số',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthFormScreen())),
            ),
          ]);
        }
        _sync();
        final wide = Responsive.isWide(context);
        final tablet = Responsive.isTablet(context);
        final header = _header(context, result);
        final chartPanel = _chartPanel(context, result, tablet: tablet);
        final side = _side(context, result, wide: wide);
        return Scaffold(
          appBar: AppBar(title: const Text('Lá số')),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 16, bottom: 40),
              child: ContentFrame(
                maxWidth: wide ? 1400 : Responsive.pageWidth,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  header,
                  const SizedBox(height: 16),
                  if (wide)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: chartPanel),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: side),
                    ])
                  else ...[chartPanel, const SizedBox(height: 16), side],
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(BuildContext context, Json result) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageIntro(eyebrow: 'Kết quả tính toán từ thư viện', title: 'Lá số Tử Vi & Bát Tự', description: chartPersonLine(result)),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Builder(
          builder: (c) => GhostButton(label: 'Chia sẻ ảnh lá số PNG', icon: Icons.image_outlined, onPressed: () => _run(c, () => TuViExport.sharePng(c, _pngKey))),
        ),
        PrimaryButton(label: 'Xem luận giải', icon: Icons.menu_book_outlined, onPressed: () => _openReading(_session.activeTopic)),
      ]),
    ]);
  }

  Widget _chartPanel(BuildContext context, Json result, {required bool tablet}) {
    final palace = _palace;
    final ordered = orderedMobilePalaces(result);
    final index = ordered.indexWhere((p) => positionKey(p) == _selected);
    final grid = RepaintBoundary(
      key: _pngKey,
      child: ColoredBox(
        color: AppColors.surface,
        child: PalaceGrid(
          result: result,
          selected: _selected,
          compact: !tablet && _view == _View.overview,
          onSelect: (p) => _select(p, reader: !tablet),
        ),
      ),
    );
    return TuViPanel(
      title: 'Tử Vi Đẩu Số — 12 cung',
      icon: '☯',
      children: [
        if (!tablet) ...[
          ChoiceBar<_View>(
            value: _view,
            options: const [(_View.overview, 'Toàn lá số'), (_View.palace, 'Đọc từng cung'), (_View.full, 'Phóng to')],
            onChanged: (v) => setState(() => _view = v),
          ),
          const SizedBox(height: 12),
        ],
        if (tablet || _view == _View.overview) ...[
          grid,
          if (!tablet) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Chạm một cung để đọc rõ · Chọn Phóng to để xem sao trên sơ đồ', style: AppText.caption)),
        ],
        if (!tablet && _view == _View.full)
          SizedBox(
            height: MediaQuery.sizeOf(context).height * .7,
            child: InteractiveViewer(
              constrained: false,
              minScale: .4,
              maxScale: 3,
              boundaryMargin: const EdgeInsets.all(40),
              child: SizedBox(width: 820, child: grid),
            ),
          ),
        if (!tablet && _view == _View.palace) ...[
          Text('Chọn cung để xem đầy đủ sao', style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.inkSoft)),
          const SizedBox(height: 6),
          Row(children: [
            IconButton.outlined(onPressed: () => _step(-1), icon: const Icon(Icons.chevron_left), tooltip: 'Cung trước'),
            const SizedBox(width: 8),
            Expanded(
              child: PickField<String>(
                label: 'Cung',
                value: _selected,
                options: [for (final p in ordered) PickOption(positionKey(p), '${p['name']}${p['isBodyPalace'] == true ? ' · Thân cư' : ''}')],
                onChanged: (v) => setState(() => _selected = v ?? _selected),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(onPressed: () => _step(1), icon: const Icon(Icons.chevron_right), tooltip: 'Cung tiếp theo'),
          ]),
          const SizedBox(height: 6),
          if (palace != null)
            Text('Cung ${index + 1} / 12${palace['isBodyPalace'] == true ? ' · Thân cư tại đây' : ''}', style: AppText.caption),
          const SizedBox(height: 10),
          if (palace != null) PalaceDetail(palace: palace),
        ],
        const SourceLine('Lá số giữ đủ 12 cung và toàn bộ sao từ kết quả tính. Ký hiệu độ sáng và Tứ Hóa được ghi ngay trên từng sao.'),
        SourceLine(((result['birth'] as Map?)?['lunarComponents'] as Map?)?['leap'] == true
            ? '${(result['calendarConvention'] as Map?)?['leapMonthRule'] ?? ''}'
            : 'Lịch âm Việt Nam, quy ước UTC+7 cố định. Ngày và giờ sinh được giữ theo thông tin đã xác nhận.'),
        SourceLine('Phiên bản quy tắc: ${result['ruleset']} · Mã đối chiếu lá số: ${result['checksum']}'),
        const SourceLine('Nguồn an sao: iztro 2.6.5 · Cung và sao được lấy trực tiếp từ kết quả tính toán, không có dữ liệu giả. Tính ngay trên thiết bị.'),
      ],
    );
  }

  Widget _side(BuildContext context, Json result, {required bool wide}) {
    final palace = _palace;
    final tablet = Responsive.isTablet(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (tablet && palace != null) ...[
        TuViPanel(title: 'Sao trong cung đang chọn', children: [PalaceDetail(palace: palace)]),
        const SizedBox(height: 16),
      ],
      TuViPanel(title: 'Bát Tự – Tứ Trụ', icon: '☷', children: [
        BaziTable(result: result),
        const SizedBox(height: 12),
        PrimaryButton(label: 'Xem luận Bát Tự chuyên sâu — 14 chủ đề', expand: true, onPressed: () => _openReading('bazi')),
        const SizedBox(height: 10),
        TuViDetails(summary: 'Đại vận Bát Tự • 2 cách tính khởi vận', children: [BaziLuck(result: result)]),
        const SourceLine('Nguồn: lunar-javascript 1.7.7 · Phái Bát Tự: sect 2'),
      ]),
      const SizedBox(height: 16),
      AppCard(child: GhostButton(label: 'Xem luận chi tiết đủ 12 cung Tử Vi', expand: true, onPressed: () => _openReading('allpalaces'))),
      const SizedBox(height: 16),
      TuViPanel(title: 'Đối chiếu Thông dụng – Trung Châu', children: [SchoolCompare(result: result)]),
      const SizedBox(height: 16),
      TuViPanel(title: 'Lưu kết quả', children: [
        Text('Lá số được tính ngay trên máy. App không gửi hồ sơ, ngày sinh hay lá số đi đâu; bạn có thể xuất tệp để giữ hoặc gửi cho người khác.', style: AppText.body),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          Builder(builder: (c) => GhostButton(label: 'Dữ liệu lá số JSON', icon: Icons.data_object, onPressed: () => _run(c, () => TuViExport.shareJson(c)))),
          Builder(builder: (c) => GhostButton(label: 'Toàn bộ luận giải TXT', icon: Icons.description_outlined, onPressed: () => _run(c, () => TuViExport.shareText(c)))),
        ]),
        const SourceLine('Dùng mã đối chiếu để kiểm tra hai lần xem cùng ngày giờ sinh. Không gửi mã hoặc báo cáo cho người khác nếu không muốn chia sẻ thông tin.'),
      ]),
    ]);
  }
}
