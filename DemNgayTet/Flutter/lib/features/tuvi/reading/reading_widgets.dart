import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/tuvi_models.dart';
import '../widgets/tuvi_widgets.dart';

/// Mở đường dẫn nguồn; đường dẫn tương đối (`/references/...`) thuộc website gốc.
Future<void> openSource(String url) async {
  final full = url.startsWith('/') ? '${ApiConfig.tuviSiteUrl}$url' : url;
  final uri = Uri.tryParse(full);
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Một mục của bài luận (`rule-reading-section` trong auto-reading.js).
class ReadingSection extends StatelessWidget {
  const ReadingSection({super.key, required this.section, this.number});

  final Json section;
  final int? number;

  @override
  Widget build(BuildContext context) {
    final ziwei = maps(section['ziweiPeriods']), bazi = maps(section['periods']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (number != null) ...[
            Text(number!.toString().padLeft(2, '0'), style: AppText.serif(size: 18, color: AppColors.primaryDeep)),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text('${section['title'] ?? ''}', style: AppText.h3)),
        ]),
        const SizedBox(height: 8),
        for (final p in strings(section['paragraphs'])) ReadingParagraph(p),
        if (ziwei.isNotEmpty) PeriodList(title: 'Đại hạn Tử Vi', periods: ziwei),
        if (bazi.isNotEmpty) PeriodList(title: 'Đại vận Bát Tự', periods: bazi),
        if (section.containsKey('sources') || section.containsKey('evidence')) SourceNote(section: section),
      ],
    );
  }
}

class PeriodList extends StatelessWidget {
  const PeriodList({super.key, required this.title, required this.periods});

  final String title;
  final List<Json> periods;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: Text(title, style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.primaryDark)),
      ),
      for (final p in periods)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p['current'] == true ? AppColors.bgAlt : AppColors.surfaceWarm,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p['current'] == true ? AppColors.primaryDeep : AppColors.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${p['label'] ?? ''}', style: AppText.sans(size: 14, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final t in (p['paragraphs'] is List ? strings(p['paragraphs']) : ['${p['text'] ?? ''}']))
              if (t.isNotEmpty) ReadingParagraph(t),
          ]),
        ),
    ]);
  }
}

/// "Căn cứ và nguồn của phần này" (`sourceNote` của auto-reading.js).
class SourceNote extends StatelessWidget {
  const SourceNote({super.key, required this.section});

  final Json section;

  @override
  Widget build(BuildContext context) {
    final sources = maps(section['sources']);
    final evidence = strings(section['evidence']);
    final classical = maps(section['classicalReferences']);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: TuViDetails(summary: 'Căn cứ và nguồn của phần này', children: [
        if (sources.isNotEmpty)
          Wrap(spacing: 4, runSpacing: 0, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Nguồn tham khảo:', style: AppText.caption),
            for (final s in sources)
              TextButton(
                onPressed: () => openSource('${s['url']}'),
                style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark, padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 36)),
                child: Text('${s['name']}', style: AppText.sans(size: 13, weight: FontWeight.w600, color: AppColors.primaryDark)),
              ),
          ]),
        for (final e in evidence) Text('• $e', style: AppText.sans(size: 13, color: AppColors.inkSoft, height: 1.45)),
        for (final c in classical)
          Text('${c['star']} tại ${c['palace']} — đối chiếu Toàn Thư, Quyển II, mục ${c['chapter']}.', style: AppText.caption),
        const SizedBox(height: 6),
        Text(
          '${section['attribution'] ?? 'Cung sao và phép tính giữ theo bộ gốc. Cách diễn đạt được biên soạn để đọc dễ hiểu; ví dụ không phải sự việc đã biết và không phải trích nguyên văn cổ thư.'}',
          style: AppText.caption,
        ),
      ]),
    );
  }
}
