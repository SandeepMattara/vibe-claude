import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'logic/on_this_day.dart';

/// "Ngày xửa ngày xưa": điều đã xảy ra vào ngày này các năm trước (Wikipedia tiếng Việt).
class OnThisDayScreen extends StatefulWidget {
  const OnThisDayScreen({super.key});

  @override
  State<OnThisDayScreen> createState() => _OnThisDayScreenState();
}

class _OnThisDayScreenState extends State<OnThisDayScreen> {
  static Future<OnThisDay>? _load;

  late final DateTime _today = _vnToday();
  late DateTime _date = _today;
  OtdScope _scope = OtdScope.all;

  /// Nhóm đang thu gọn — mặc định chỉ mở "Sự kiện" (Sinh / Mất thường rất dài).
  final _collapsed = {OtdCategory.births, OtdCategory.deaths};

  static DateTime _vnToday() {
    final n = LunarCore.nowVn();
    return DateTime(n.year, n.month, n.day);
  }

  // ~3 MB JSON → giải mã ở isolate khác cho khỏi khựng giao diện.
  static Future<OnThisDay> _read() async {
    final raw = await rootBundle.loadString('assets/onthisday/vi.json');
    return OnThisDay.fromJson(await compute(_decode, raw));
  }

  static Map<String, dynamic> _decode(String raw) => jsonDecode(raw) as Map<String, dynamic>;

  static const _weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ nhật'];

  void _shift(int days) => setState(() => _date = DateTime(_date.year, _date.month, _date.day + days));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Xem ngày này năm xưa',
    );
    if (picked != null) setState(() => _date = DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OnThisDay>(
      future: _load ??= _read(),
      builder: (context, snap) {
        final data = snap.data;
        return AppPage(
          title: 'Ngày xửa ngày xưa',
          reading: true,
          children: [
            _dateBar(),
            const SizedBox(height: 14),
            if (snap.hasError)
              const ErrorRetry(message: 'Chưa đọc được dữ liệu. Vui lòng mở lại trang.')
            else if (data == null)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: AppColors.primaryDeep)),
              )
            else ...[
              _scopeChips(data),
              const SizedBox(height: 18),
              ..._sections(data),
              const SizedBox(height: 24),
              const DisclaimerNote(
                'Nguồn: Wikipedia tiếng Việt, giấy phép CC BY-SA 4.0 — bấm vào từng mục để xem bài gốc. '
                'Nhãn "Việt Nam" / "Thế giới" được gắn tự động theo từ khoá nên có thể chưa chính xác.',
              ),
            ],
          ],
        );
      },
    );
  }

  /// ‹  Thứ Hai, 16 tháng 11  ›  — bấm ngày để chọn ngày khác.
  Widget _dateBar() {
    final isToday = _date == _today;
    return Column(
      children: [
        Row(
          children: [
            IconButton(tooltip: 'Ngày trước', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(
              child: InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Text('Ngày ${_date.day} tháng ${_date.month}', style: AppText.h2.copyWith(fontSize: 22)),
                      Text(_weekdays[_date.weekday - 1], style: AppText.caption),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(tooltip: 'Ngày sau', onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
          ],
        ),
        if (!isToday)
          TextButton.icon(
            onPressed: () => setState(() => _date = _today),
            icon: const Icon(Icons.today_outlined, size: 18),
            label: const Text('Về hôm nay'),
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark),
          ),
      ],
    );
  }

  Widget _scopeChips(OnThisDay data) {
    const labels = {OtdScope.all: 'Tất cả', OtdScope.vn: 'Việt Nam', OtdScope.world: 'Thế giới'};
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        for (final s in OtdScope.values)
          ChoiceChip(
            label: Text('${labels[s]} (${data.count(_date, s)})'),
            selected: _scope == s,
            showCheckmark: false,
            onSelected: (_) => setState(() => _scope = s),
            labelStyle: AppText.sans(
              size: 13.5,
              weight: FontWeight.w700,
              color: _scope == s ? AppColors.onPrimary : AppColors.ink,
            ),
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: _scope == s ? AppColors.primary : AppColors.lineStrong),
            shape: const StadiumBorder(),
          ),
      ],
    );
  }

  List<Widget> _sections(OnThisDay data) {
    final out = <Widget>[];
    for (final c in OtdCategory.values) {
      final items = data.items(_date, c, _scope);
      final open = !_collapsed.contains(c);
      out
        ..add(
          InkWell(
            onTap: () => setState(() => open ? _collapsed.add(c) : _collapsed.remove(c)),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(child: Eyebrow(c.label)),
                  Text('${items.length} mục', style: AppText.caption),
                  const SizedBox(width: 4),
                  Icon(open ? Icons.expand_less : Icons.expand_more, color: AppColors.inkMuted),
                ],
              ),
            ),
          ),
        )
        ..add(
          !open
              ? const SizedBox.shrink()
              : items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(
                    _scope == OtdScope.vn ? 'Ngày này chưa có mục liên quan Việt Nam.' : 'Chưa có dữ liệu.',
                    style: AppText.caption,
                  ),
                )
              : AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, item) in items.indexed) ...[
                        if (i > 0) Divider(height: 1, indent: 78, color: AppColors.line),
                        _ItemTile(item: item, nowYear: _today.year),
                      ],
                    ],
                  ),
                ),
        )
        ..add(const SizedBox(height: 10));
    }
    return out;
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item, required this.nowYear});

  final OtdItem item;
  final int nowYear;

  @override
  Widget build(BuildContext context) {
    final url = item.url;
    final ago = item.year == null ? null : nowYear - item.year!;
    return InkWell(
      onTap: url == null ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 56,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.yearLabel.isEmpty ? '—' : item.yearLabel,
                    style: AppText.sans(size: 15, weight: FontWeight.w800, color: AppColors.primaryDark),
                  ),
                  if (ago != null && ago > 0) Text('$ago năm', style: AppText.sans(size: 10.5, color: AppColors.inkMuted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.text, style: AppText.sans(size: 14, color: AppColors.ink, height: 1.4)),
                  if (item.vn) ...[
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.tetRed, borderRadius: BorderRadius.circular(20)),
                      child: Text(
                        'Việt Nam',
                        style: AppText.sans(
                          size: 10.5,
                          weight: FontWeight.w800,
                          color: AppColors.isDark ? AppColors.bg : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (url != null) ...[
              const SizedBox(width: 6),
              Icon(Icons.open_in_new, size: 16, color: AppColors.inkMuted),
            ],
          ],
        ),
      ),
    );
  }
}
