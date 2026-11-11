import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/hai_loc_data.dart';

/// Kết quả một lần gieo: quẻ rút được + thông điệp "thẻ lộc" (tiêu đề như web).
class LocResult {
  const LocResult({required this.que, required this.message});

  final Que que;
  final LocMessage message;
}

/// Thẻ kết quả "Lời Linh Ứng". Bố cục theo thẻ của web (biểu tượng thẻ xăm, nhãn, tiêu đề
/// trong ngoặc kép, các ô thông tin, lời nhắc in nghiêng); nội dung lấy từ quẻ trong app.
class FortuneCard extends StatelessWidget {
  const FortuneCard({super.key, required this.data, required this.result});

  final HaiLocData data;
  final LocResult result;

  static const _icons = <String, IconData>{
    'congDanh': Icons.workspace_premium_outlined,
    'taiLoc': Icons.savings_outlined,
    'tinhDuyen': Icons.favorite_border,
    'giaDao': Icons.home_outlined,
    'sucKhoe': Icons.spa_outlined,
  };

  /// Bản chữ để chia sẻ.
  static String shareText(HaiLocData data, LocResult r) {
    final q = r.que;
    return [
      'Quẻ số ${q.so} · ${q.ten} (${q.hang})',
      '"${r.message.content}"',
      '',
      ...q.tho,
      '',
      q.yNghia,
      for (final e in data.linhVuc.entries) '${e.value}: ${q.loiKhuyen[e.key]}',
      '',
      '"${q.loiNhac}"',
      '— Hái lộc đầu xuân · ${data.source}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final q = result.que;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(color: AppColors.ink.withValues(alpha: .06), blurRadius: 30, offset: const Offset(0, 8)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: LayoutBuilder(builder: (context, c) {
        final twoCols = c.maxWidth >= 440;
        final tiles = [
          for (final e in data.linhVuc.entries)
            _InfoTile(icon: _icons[e.key] ?? Icons.star_border, label: e.value, text: q.loiKhuyen[e.key] ?? ''),
        ];
        return Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: AppColors.bgAlt, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Image.asset('assets/hai_loc/que_stick_new.png', width: 44, height: 44),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text('QUẺ SỐ ${q.so}', style: AppText.eyebrow),
                _RankChip(q.hang),
              ],
            ),
            const SizedBox(height: 8),
            Text(q.ten, textAlign: TextAlign.center, style: AppText.serif(size: 26, height: 1.25)),
            const SizedBox(height: 18),
            // Bốn câu thơ của quẻ.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: [
                  for (final line in q.tho)
                    Text(
                      line,
                      textAlign: TextAlign.center,
                      style: AppText.serif(
                        size: 16.5,
                        weight: FontWeight.w500,
                        height: 1.65,
                        style: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(data.label('resultKicker').toUpperCase(), style: AppText.eyebrow, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              '"${result.message.content}"',
              textAlign: TextAlign.center,
              style: AppText.serif(size: 21, height: 1.3, color: AppColors.primaryDark),
            ),
            const SizedBox(height: 14),
            Text(q.yNghia, textAlign: TextAlign.center, style: AppText.sans(size: 14.5, color: AppColors.inkSoft)),
            const SizedBox(height: 18),
            if (twoCols)
              for (var i = 0; i < tiles.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 12),
                // Ô lẻ cuối cùng trải hết hàng, như ô "Hướng xuất hành" của web.
                if (i + 1 < tiles.length)
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: tiles[i]),
                      const SizedBox(width: 12),
                      Expanded(child: tiles[i + 1]),
                    ]),
                  )
                else
                  tiles[i],
              ]
            else
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                tiles[i],
              ],
            const SizedBox(height: 18),
            Divider(height: 1, color: AppColors.line),
            const SizedBox(height: 16),
            Text('LỜI NHẮC ĐẦU NĂM', style: AppText.eyebrow),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                '"${q.loiNhac}"',
                textAlign: TextAlign.center,
                style: AppText.serif(
                  size: 16,
                  weight: FontWeight.w400,
                  color: AppColors.inkSoft,
                  height: 1.6,
                  style: FontStyle.italic,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// Nhãn xếp hạng quẻ.
class _RankChip extends StatelessWidget {
  const _RankChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: AppText.sans(size: 12, weight: FontWeight.w700, color: AppColors.onPrimary, height: 1.2),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.text});

  final IconData icon;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 16, color: AppColors.primaryDark),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label.toUpperCase(),
                style: AppText.sans(size: 11.5, weight: FontWeight.w700, color: AppColors.inkSoft, spacing: .8),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(text, style: AppText.sans(size: 14, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}
