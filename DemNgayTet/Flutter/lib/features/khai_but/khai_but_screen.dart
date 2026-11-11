// Màn "Khai bút đầu năm" — clone trang /khai-but-dau-nam của locdaunam.com.
// Chunk gốc: data/raw/locdaunam/js/06wopigofsgd_.js (module 14702). Web xuất ảnh bằng
// html2canvas (chunk 18_25680knfu7.js, scale 4) → app dùng RepaintBoundary → PNG → share_plus.
//
// Web: viết lời (tối đa 300 ký tự) trên tờ liễn → "Khai bút" → thiệp hoàn chỉnh → "Lưu bức liễn".
// App thêm: tên người viết, chọn giấy / kiểu chữ / màu mực, câu gợi ý, xem trước trực tiếp,
// lưu nháp (shared_preferences `khai_but.draft`).

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/khai_but_data.dart';
import 'logic/khai_but_logic.dart';
import 'widgets/khai_but_card.dart';
import 'widgets/style_pickers.dart';

class KhaiButScreen extends StatefulWidget {
  const KhaiButScreen({super.key});

  @override
  State<KhaiButScreen> createState() => _KhaiButScreenState();
}

class _KhaiButScreenState extends State<KhaiButScreen> {
  KhaiButData? _data;
  KhaiButDraft _draft = const KhaiButDraft();
  final _text = TextEditingController();
  final _name = TextEditingController();
  final _cardKey = GlobalKey();
  final _shareKey = GlobalKey();
  bool _done = false; // `m` trên web: đã bấm "Khai bút"
  bool _saving = false; // `x`
  Timer? _saveTimer;

  // Ngày cố định lúc mở trang, như `useState(new Date().toLocaleDateString(...))`.
  final String _date = KhaiButLogic.dateLine(DateTime.now());

  @override
  void initState() {
    super.initState();
    Future.wait([KhaiButData.load(), KhaiButDraftStore.load()]).then((r) {
      if (!mounted) return;
      final draft = r[1] as KhaiButDraft;
      _text.text = draft.text;
      _name.text = draft.name;
      setState(() {
        _data = r[0] as KhaiButData;
        _draft = draft;
      });
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    KhaiButDraftStore.save(_draft);
    _text.dispose();
    _name.dispose();
    super.dispose();
  }

  void _update(KhaiButDraft d) {
    setState(() => _draft = d);
    // Gom nhiều lần gõ phím thành một lần ghi.
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () => KhaiButDraftStore.save(_draft));
  }

  void _pickWish(String wish) {
    final t = KhaiButLogic.clamp(wish, _data!.maxLength);
    _text.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    _update(_draft.copyWith(text: t));
  }

  void _submit() {
    if (_draft.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    setState(() => _done = true);
  }

  /// Chụp thiệp (phóng 4 lần như `scale:4` của web) → PNG → bảng chia sẻ / lưu ảnh.
  Future<void> _export({required bool share}) async {
    if (_saving) return;
    setState(() => _saving = true);
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final w = boundary.size.width;
      final image = await boundary.toImage(pixelRatio: (1800 / w).clamp(2.0, 6.0));
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${KhaiButLogic.fileName(DateTime.now())}');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: share ? '${_data!.label('cardTitle')} · ${_data!.source}' : null,
        sharePositionOrigin: origin,
      ));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Có lỗi khi tải ảnh. Vui lòng thử lại!')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return const AppPage(title: 'Khai bút đầu năm', children: [
        Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
      ]);
    }
    final twoPane = Responsive.isTablet(context) && MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height * .9 ||
        Responsive.isWide(context);
    final intro = PageIntro(
      eyebrow: data.heading('eyebrow'),
      title: data.heading('title'),
      description: data.heading('description'),
      trailing: _Seal(data.heading('seal')),
    );
    final preview = _preview(data);
    final controls = _controls(data);

    return AppPage(
      title: 'Khai bút đầu năm',
      children: [
        intro,
        const SizedBox(height: 24),
        if (twoPane)
          // iPad: điều khiển bên trái, thiệp bên phải.
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: controls),
            const SizedBox(width: 32),
            Expanded(flex: 4, child: preview),
          ])
        else ...[
          preview,
          const SizedBox(height: 24),
          if (!_done) controls,
        ],
        const SizedBox(height: 32),
        ContentFrame(maxWidth: 672, padding: EdgeInsets.zero, child: _article(data)),
      ],
    );
  }

  Widget _preview(KhaiButData data) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 450),
        child: Column(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: RepaintBoundary(
              key: _cardKey,
              child: KhaiButCard(data: data, draft: _draft, dateLine: _date),
            ),
          ),
          const SizedBox(height: 20),
          if (_done) ...[
            KeyedSubtree(
              key: _shareKey,
              child: PrimaryButton(
                label: _saving ? data.label('saving') : data.label('save'),
                icon: Icons.download,
                large: true,
                expand: true,
                loading: _saving,
                onPressed: () => _export(share: false),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              GhostButton(label: data.label('share'), icon: Icons.share, onPressed: _saving ? null : () => _export(share: true)),
              GhostButton(label: 'Viết lại', icon: Icons.edit, onPressed: () => setState(() => _done = false)),
            ]),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: Text(data.label('home'), style: AppText.sans(weight: FontWeight.w700, color: AppColors.primaryDark)),
            ),
          ] else
            PrimaryButton(
              label: data.label('submit').toUpperCase(),
              icon: Icons.draw_outlined,
              onPressed: _draft.text.trim().isEmpty ? null : _submit,
            ),
        ]),
      ),
    );
  }

  Widget _controls(KhaiButData data) {
    final max = data.maxLength;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PickerLabel(data.label('composeTitle')),
      TextField(
        controller: _text,
        minLines: 4,
        maxLines: 8,
        inputFormatters: [_RuneLimit(max)],
        decoration: InputDecoration(
          hintText: data.label('placeholder'),
          helperText: '${data.label('counterPrefix')}${KhaiButLogic.length(_draft.text)}/$max',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          filled: true,
          fillColor: AppColors.surface,
        ),
        style: AppText.sans(size: 16, color: AppColors.ink),
        onChanged: (v) => _update(_draft.copyWith(text: v)),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _name,
        maxLength: 40,
        decoration: InputDecoration(
          labelText: 'Tên người viết (không bắt buộc)',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          filled: true,
          fillColor: AppColors.surface,
          counterText: '',
        ),
        onChanged: (v) => _update(_draft.copyWith(name: v)),
      ),
      const SizedBox(height: 20),
      const PickerLabel('Gợi ý lời khai bút'),
      WishSuggestions(groups: data.wishGroups, onPick: _pickWish),
      const SizedBox(height: 16),
      const PickerLabel('Kiểu giấy'),
      PaperPicker(
        selected: _draft.paper,
        onChanged: (p) => _update(_draft.copyWith(paper: p.id, ink: p.defaultInk)),
      ),
      const SizedBox(height: 20),
      const PickerLabel('Kiểu chữ'),
      FontPicker(selected: _draft.font, onChanged: (f) => _update(_draft.copyWith(font: f.id))),
      const SizedBox(height: 20),
      const PickerLabel('Màu mực'),
      InkPicker(selected: _draft.ink, onChanged: (i) => _update(_draft.copyWith(ink: i.id))),
    ]);
  }

  Widget _article(KhaiButData data) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(data.articleTitle, style: AppText.h3),
      for (final p in data.articleParagraphs) ...[
        const SizedBox(height: 8),
        Text(p, style: AppText.sans(size: 13.5, color: AppColors.inkSoft, height: 1.6)),
      ],
    ]);
  }
}

/// Giới hạn theo ký tự (rune), như `slice(0, 300)` của web.
class _RuneLimit extends TextInputFormatter {
  _RuneLimit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (KhaiButLogic.length(newValue.text) <= max) return newValue;
    final t = KhaiButLogic.clamp(newValue.text, max);
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

class _Seal extends StatelessWidget {
  const _Seal(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -.08,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.tetRed, width: 1.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text, style: AppText.serif(size: 14, color: AppColors.tetRed, height: 1)),
      ),
    );
  }
}
