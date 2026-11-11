import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/layout/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../data/xam_models.dart';
import '../logic/xam_report.dart';

/// Lời giải một quẻ — cùng thứ tự khối với `renderFortune()` trong utilities-ui.js:
/// đầu đề → nút xuất → hạng → thơ song ngữ → mục lục → 8 chương → nguồn.
class XamReadingView extends StatefulWidget {
  const XamReadingView({
    super.key,
    required this.stick,
    required this.intent,
    required this.intents,
    required this.onIntentChanged,
    this.drawn = true,
  });

  final XamStick stick;
  final XamIntent intent;
  final List<XamIntent> intents;
  final ValueChanged<XamIntent> onIntentChanged;

  /// false khi mở từ danh sách tra cứu (không phải quẻ vừa rút).
  final bool drawn;

  @override
  State<XamReadingView> createState() => _XamReadingViewState();
}

class _XamReadingViewState extends State<XamReadingView> {
  final _poemKey = GlobalKey();
  final _shareKey = GlobalKey();
  final Map<String, GlobalKey> _partKeys = {};
  String _status = '';

  XamStick get f => widget.stick;

  String get _report => fortuneReportText(f, widget.intent.key, widget.intent.reportLabel);

  @override
  void didUpdateWidget(XamReadingView old) {
    super.didUpdateWidget(old);
    if (old.stick != widget.stick) _status = '';
  }

  GlobalKey _keyFor(String id) => _partKeys.putIfAbsent(id, GlobalKey.new);

  void _jump(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    final reduce = MediaQuery.of(context).disableAnimations;
    Scrollable.ensureVisible(
      ctx,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 420),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _report));
      if (mounted) setState(() => _status = XamRevealTexts.copied);
    } catch (_) {
      if (mounted) setState(() => _status = XamRevealTexts.copyFailed);
    }
  }

  Future<void> _shareTxt() async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${fortuneReportFileName(f)}');
      // BOM như web để các trình đọc TXT nhận đúng UTF-8.
      await file.writeAsString('﻿$_report');
      final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'text/plain')],
        subject: '${f.system.label} · Quẻ ${f.id}',
        // iPad bắt buộc có điểm neo cho popover chia sẻ.
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
      if (mounted) setState(() => _status = XamRevealTexts.savedTxt);
    } catch (_) {
      if (mounted) setState(() => _status = XamRevealTexts.copyFailed);
    }
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {/* không mở được liên kết thì bỏ qua, nội dung vẫn đủ trong app */}
  }

  @override
  Widget build(BuildContext context) {
    final sections = f.sectionsFor(widget.intent.key);
    final big = Responsive.isTablet(context);
    final bodyStyle = AppText.sans(size: big ? 17 : 16, height: 1.65, color: AppColors.ink);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(XamRevealTexts.readingKicker(f, widget.intent), style: AppText.eyebrow),
        if (!widget.drawn) ...[
          const SizedBox(height: 4),
          Text('Đang xem từ danh sách tra cứu — không phải quẻ vừa rút.', style: AppText.caption),
        ],
        const SizedBox(height: 8),
        Text(f.title, style: AppText.serif(size: big ? 30 : 25)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            GhostButton(key: _shareKey, label: '↓ Tải lời giải TXT', onPressed: _shareTxt),
            GhostButton(label: 'Sao chép lời giải', onPressed: _copy),
          ],
        ),
        if (_status.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_status, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
        ],
        if (f.grade.isNotEmpty) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.lineStrong),
              ),
              child: Text(
                'Xăm ${f.grade} · theo bản nguồn',
                style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.primaryDark),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _poem(big),
        const SizedBox(height: 18),
        _intentPicker(),
        const SizedBox(height: 14),
        _toc(sections),
        const SizedBox(height: 8),
        for (var i = 0; i < sections.length; i++)
          Padding(
            key: _keyFor(sections[i].id),
            padding: const EdgeInsets.only(top: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${i + 1}. ${sections[i].title}', style: AppText.serif(size: big ? 21 : 19, height: 1.3)),
                const SizedBox(height: 4),
                Container(height: 2, width: 40, color: AppColors.primaryDeep),
                for (final p in sections[i].paragraphs)
                  Padding(padding: const EdgeInsets.only(top: 10), child: SelectableText(p, style: bodyStyle)),
              ],
            ),
          ),
        const SizedBox(height: 22),
        _sources(),
      ],
    );
  }

  Widget _poem(bool big) {
    final original = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Nguyên văn', style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.primaryDark)),
        const SizedBox(height: 8),
        SelectableText(
          f.columnOriginal,
          style: TextStyle(fontSize: big ? 23 : 21, height: 1.75, color: AppColors.ink, letterSpacing: 1.5),
        ),
      ],
    );
    final meaning = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(f.translationHeading,
            style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.primaryDark)),
        const SizedBox(height: 8),
        SelectableText(
          f.columnTranslation,
          style: AppText.serif(size: big ? 17.5 : 16.5, weight: FontWeight.w500, height: 1.7, style: FontStyle.italic),
        ),
      ],
    );
    return AppCard(
      key: _poemKey,
      color: AppColors.surfaceWarm,
      borderColor: AppColors.lineStrong,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Bài thơ và nghĩa tiếng Việt', style: AppText.h3),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, c) {
            // Hai cột như web khi đủ rộng; hẹp thì xếp dọc.
            if (c.maxWidth >= 520) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: original),
                  const SizedBox(width: 20),
                  Expanded(flex: 6, child: meaning),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [original, Divider(height: 28, color: AppColors.lineStrong), meaning],
            );
          }),
          const SizedBox(height: 12),
          Text(XamRevealTexts.poemFootnote(f), style: AppText.caption),
        ],
      ),
    );
  }

  /// Chủ đề chiêm nghiệm (FORTUNE_INTENTS). Đổi chủ đề không rút lại quẻ.
  Widget _intentPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Đặt lời giải cạnh', style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.inkSoft)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in widget.intents)
              ChoiceChip(
                label: Text(i.label),
                selected: i.key == widget.intent.key,
                onSelected: (_) => widget.onIntentChanged(i),
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.surface,
                side: BorderSide(color: AppColors.lineStrong),
                labelStyle: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.onPrimary),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                showCheckmark: false,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(widget.intent.guide, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
      ],
    );
  }

  /// "Đến phần muốn đọc" — mục lục cho lời giải dài.
  Widget _toc(List<XamSection> sections) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          leading: Icon(Icons.format_list_numbered, color: AppColors.primaryDark),
          title: Text('Đến phần muốn đọc', style: AppText.bodyStrong),
          childrenPadding: const EdgeInsets.only(bottom: 8),
          children: [
            _tocRow('Bài thơ và bản dịch', () => _jump(_poemKey)),
            for (var i = 0; i < sections.length; i++)
              _tocRow('${i + 1}. ${sections[i].title}', () => _jump(_keyFor(sections[i].id))),
          ],
        ),
      ),
    );
  }

  Widget _tocRow(String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                Expanded(child: Text(label, style: AppText.sans(size: 14.5, color: AppColors.ink))),
                Icon(Icons.south, size: 16, color: AppColors.inkMuted),
              ],
            ),
          ),
        ),
      );

  Widget _sources() {
    final t = f.traditional;
    final small = AppText.sans(size: 14, height: 1.6, color: AppColors.inkSoft);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWarm,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          title: Text(XamRevealTexts.sourceTitle(f), style: AppText.bodyStrong),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.sourceScope, style: small),
            _link('Đọc bài nguồn ↗', f.source),
            if (t != null) ...[
              const SizedBox(height: 10),
              Text('Giải rằng — nguyên văn của bản xăm', style: AppText.bodyStrong),
              const SizedBox(height: 6),
              SelectableText(t.original,
                  style: TextStyle(fontSize: 19, height: 1.7, color: AppColors.ink, letterSpacing: 1.2)),
              if (t.retrievedFrom.isNotEmpty && t.retrievedFrom != f.source)
                _link('Bản giải cùng nhà xuất bản ↗', t.retrievedFrom),
            ],
            const SizedBox(height: 10),
            Text(XamRevealTexts.sourceClosing(f), style: small),
          ],
        ),
      ),
    );
  }

  Widget _link(String label, String url) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => _open(url),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primaryDark,
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            textStyle: AppText.sans(size: 14, weight: FontWeight.w700),
          ),
          child: Text(label),
        ),
      );
}
