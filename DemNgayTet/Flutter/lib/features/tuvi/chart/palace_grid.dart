import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/tuvi_models.dart';

/// Lưới 12 cung quanh ô giữa — `chartLayout` (app.js) + quy ước màu sao của chart-svg.js.
///
/// [compact]: bản gọn cho iPhone (chỉ chính tinh + số phụ tinh), giống sơ đồ tổng quan của web.
class PalaceGrid extends StatelessWidget {
  const PalaceGrid({
    super.key,
    required this.result,
    required this.selected,
    required this.onSelect,
    this.compact = false,
  });

  final Json result;
  final String? selected;
  final ValueChanged<Json> onSelect;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final lookup = {for (final p in palacesOf(result)) positionKey(p): p};
    return LayoutBuilder(builder: (context, box) {
      final cell = box.maxWidth / 4;
      // Chiều cao ô theo nội dung dày nhất để mọi ô bằng nhau, như bản in của web.
      final cellH = compact ? cell * 1.25 : _fullHeight(lookup.values, cell);
      return SizedBox(
        width: box.maxWidth,
        height: cellH * 4,
        child: Stack(children: [
          Positioned(
            left: cell,
            top: cellH,
            width: cell * 2,
            height: cellH * 2,
            child: _Center(result: result, compact: compact),
          ),
          for (var r = 0; r < 4; r++)
            for (var c = 0; c < 4; c++)
              if (!(r > 0 && r < 3 && c > 0 && c < 3) && lookup['$r,$c'] != null)
                Positioned(
                  left: c * cell,
                  top: r * cellH,
                  width: cell,
                  height: cellH,
                  child: _Cell(
                    palace: lookup['$r,$c']!,
                    compact: compact,
                    selected: selected == '$r,$c',
                    onTap: () => onSelect(lookup['$r,$c']!),
                  ),
                ),
        ]),
      );
    });
  }

  static double _fullHeight(Iterable<Json> palaces, double cell) {
    var lines = 0;
    for (final p in palaces) {
      final stars = starsOf(p);
      final major = stars.where(isMajor).length, minor = stars.length - major;
      // Ước lượng số dòng: chính tinh ~1 dòng/sao, phụ tinh xếp ~2 sao/dòng khi ô rộng.
      final perLine = cell > 200 ? 2 : 1;
      lines = lines < major + (minor / perLine).ceil() ? major + (minor / perLine).ceil() : lines;
    }
    return (64 + lines * 17.5).clamp(cell * .9, double.infinity);
  }
}

const _brightShort = {'Miếu': 'M', 'Vượng': 'V', 'Đắc': 'Đ', 'Lợi': 'L', 'Bình': 'B', 'Bất': 'BT', 'Hãm': 'H'};
const _hard = {'kinhduong', 'dala', 'hoatinh', 'linhtinh', 'diakhong', 'diakiep'};
const _aids = {'taphu', 'huubat', 'vanxuong', 'vankhuc', 'thienkhoi', 'thienviet', 'locton', 'thienma'};

/// "Tên (M) [Lộc]" như chart-svg.js.
String starTitle(Json s, {bool short = true}) {
  final b = '${s['brightness'] ?? ''}', m = '${s['mutagen'] ?? ''}';
  return '${s['name']}${b.isEmpty ? '' : ' (${short ? (_brightShort[b] ?? b) : b})'}${m.isEmpty ? '' : ' [$m]'}';
}

Color starColor(Json s) {
  if ('${s['mutagen'] ?? ''}'.isNotEmpty) return AppColors.tetRed;
  final k = normalizeKey(s['name']);
  if (_hard.contains(k)) return AppColors.bad;
  if (_aids.contains(k)) return AppColors.good;
  return AppColors.ink;
}

class _Cell extends StatelessWidget {
  const _Cell({required this.palace, required this.compact, required this.selected, required this.onTap});

  final Json palace;
  final bool compact;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stars = starsOf(palace);
    final major = stars.where(isMajor).toList(), minor = stars.where((s) => !isMajor(s)).toList();
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text('${palace['stem']} ${palace['branch']}',
                maxLines: 1, overflow: TextOverflow.clip, style: AppText.sans(size: compact ? 9.5 : 11, color: AppColors.inkMuted, height: 1.2)),
          ),
          if (palace['isBodyPalace'] == true)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(color: AppColors.tetRed, borderRadius: BorderRadius.circular(3)),
              child: Text('THÂN', style: AppText.sans(size: compact ? 7.5 : 9, weight: FontWeight.w700, color: AppColors.surface, height: 1.1)),
            ),
        ]),
        Text(
          '${palace['name']}'.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppText.sans(size: compact ? 10.5 : 13, weight: FontWeight.w700, height: 1.3),
        ),
        SizedBox(height: compact ? 2 : 4),
        if (major.isEmpty)
          Text('Vô chính diệu', textAlign: TextAlign.center, style: AppText.sans(size: compact ? 9 : 11, color: AppColors.inkMuted, height: 1.25)),
        for (final s in major)
          Text(
            starTitle(s),
            textAlign: TextAlign.center,
            maxLines: compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.sans(size: compact ? 9.5 : 12.5, weight: FontWeight.w700, color: starColor(s), height: 1.25),
          ),
        if (compact)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('+${minor.length} phụ tinh', textAlign: TextAlign.center, style: AppText.sans(size: 8.5, color: AppColors.inkMuted, height: 1.2)),
          )
        else ...[
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 0, children: [
            for (final s in minor)
              Text(starTitle(s), style: AppText.sans(size: 10.5, weight: FontWeight.w500, color: starColor(s), height: 1.4)),
          ]),
        ],
      ],
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '${palace['name']}, ${palace['stem']} ${palace['branch']}, ${stars.length} sao',
      child: Material(
        color: selected ? AppColors.bgAlt : AppColors.surface,
        shape: Border.all(color: selected ? AppColors.primaryDeep : AppColors.line, width: selected ? 2 : .8),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: EdgeInsets.all(compact ? 3 : 6), child: ClipRect(child: body)),
        ),
      ),
    );
  }
}

class _Center extends StatelessWidget {
  const _Center({required this.result, required this.compact});

  final Json result;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final b = (result['birth'] as Map?) ?? const {}, z = (result['ziwei'] as Map?) ?? const {};
    final name = '${b['name'] ?? ''}'.isEmpty ? 'Người xem' : '${b['name']}';
    final small = AppText.sans(size: compact ? 9.5 : 12, color: AppColors.inkSoft, height: 1.35);
    return Container(
      decoration: BoxDecoration(color: AppColors.surfaceWarm, border: Border.all(color: AppColors.line, width: .8)),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('☯', style: AppText.serif(size: compact ? 26 : 36, color: AppColors.primaryDeep, height: 1)),
          const SizedBox(height: 4),
          Text('Lá số Tử Vi', style: AppText.serif(size: compact ? 14 : 18)),
          const SizedBox(height: 4),
          Text(name, style: small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink), textAlign: TextAlign.center),
          Text('${z['fiveElementsClass'] ?? ''}', style: small),
          Text('${z['soul'] ?? ''} · ${z['body'] ?? ''}', style: small),
          Text('${b['solarDate'] ?? ''}', style: small),
          Text('${b['lunarDate'] ?? ''} âm lịch', style: small),
          const SizedBox(height: 2),
          Text('${result['ruleset'] ?? ''}', style: small.copyWith(fontSize: compact ? 7 : 9, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// Chi tiết sao của một cung — `showPalace` (app.js).
class PalaceDetail extends StatelessWidget {
  const PalaceDetail({super.key, required this.palace});

  final Json palace;

  @override
  Widget build(BuildContext context) {
    final stars = starsOf(palace);
    final major = stars.where(isMajor).toList(), minor = stars.where((s) => !isMajor(s)).toList();
    Widget item(Json s) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '• ${s['name']}', style: AppText.sans(size: 14.5, weight: FontWeight.w700, color: starColor(s))),
            if ('${s['brightness'] ?? ''}'.isNotEmpty) TextSpan(text: ' · ${s['brightness']}', style: AppText.sans(size: 14, color: AppColors.inkSoft)),
            if ('${s['mutagen'] ?? ''}'.isNotEmpty)
              TextSpan(text: ' · Tứ Hóa: ${s['mutagen']}', style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.tetRed)),
          ])),
        );
    Widget group(String title, List<Json> list, String empty) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.primaryDark, spacing: .5)),
            const SizedBox(height: 6),
            if (list.isEmpty) Text(empty, style: AppText.body) else ...list.map(item),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${palace['name']} — ${palace['stem']} ${palace['branch']}', style: AppText.h3),
        const SizedBox(height: 4),
        Text('Cung này có ${stars.length} sao. Dưới đây là danh sách sao để đối chiếu khi luận.', style: AppText.caption),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, box) {
          final a = group('Chính tinh', major, 'Không có chính tinh.'), b = group('Phụ tinh', minor, 'Không có phụ tinh.');
          if (box.maxWidth < 420) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 12), b]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 16), Expanded(child: b)]);
        }),
      ],
    );
  }
}
