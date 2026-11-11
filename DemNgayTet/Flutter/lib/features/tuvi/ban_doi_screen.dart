import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/tuvi_models.dart';
import 'data/tuvi_session.dart';
import 'engine/chart_source.dart';
import 'engine/tuvi_engine.dart';
import 'spouse/relationship_panel.dart';
import 'widgets/birth_form.dart';
import 'widgets/tuvi_widgets.dart';

/// "Bạn đời" — phần dựa trên quy tắc của mục Bạn đời AI (home.html `#spouse`):
/// căn cứ cung Phu Thê (`spouseVisualContext`, spouse-prompt.js) + đọc kết hợp hai lá số
/// vợ/chồng (`makeRelationshipReading`). Bỏ phần viết prompt tạo ảnh cho ChatGPT vì app không dùng LLM.
class BanDoiScreen extends StatelessWidget {
  const BanDoiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = TuViSession.instance;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final result = session.result;
        final wide = Responsive.isWide(context);
        return AppPage(title: 'Bạn đời', reading: !wide, children: [
          const PageIntro(
            eyebrow: 'Lấy cảm hứng từ cung Phu Thê',
            title: 'Bạn đời theo lá số',
            description: 'Tượng nghĩa cung Phu Thê và bài đọc kết hợp lá số hai vợ chồng. Lá số không dự đoán gương mặt hoặc xác định người bạn đời tương lai.',
          ),
          const SizedBox(height: 18),
          if (result == null)
            TuViEmptyState(
              title: 'Cần lập lá số trước',
              buttonLabel: 'Nhập thông tin sinh',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthFormScreen())),
            )
          else if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _SpouseFacts(key: ValueKey(session.checksum), result: result)),
              const SizedBox(width: 16),
              const Expanded(child: TuViPanel(title: 'Kết hợp lá số hai vợ chồng', children: [RelationshipPanel()])),
            ])
          else ...[
            _SpouseFacts(key: ValueKey(session.checksum), result: result),
            const SizedBox(height: 16),
            const TuViPanel(title: 'Kết hợp lá số hai vợ chồng', children: [RelationshipPanel()]),
          ],
        ]);
      },
    );
  }
}

class _SpouseFacts extends StatefulWidget {
  const _SpouseFacts({super.key, required this.result});

  final Json result;

  @override
  State<_SpouseFacts> createState() => _SpouseFactsState();
}

class _SpouseFactsState extends State<_SpouseFacts> {
  late final Future<Json> _ctx = TuViEngine.instance.spouseContext(widget.result);

  @override
  Widget build(BuildContext context) {
    return TuViPanel(title: 'Căn cứ lá số tại cung Phu Thê', children: [
      FutureBuilder<Json>(
        future: _ctx,
        builder: (context, snap) {
          if (snap.hasError) return Text(snap.error is TuViException ? (snap.error as TuViException).message : '${snap.error}', style: AppText.body);
          if (!snap.hasData) return const TuViBusy('Đang đọc cung Phu Thê…');
          final c = snap.data!;
          final opposite = c['opposite'] as Map?;
          Widget fact(String k, String v) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$k ', style: AppText.sans(size: 14.5, weight: FontWeight.w700)),
                  TextSpan(text: v, style: AppText.sans(size: 14.5, color: AppColors.inkSoft)),
                ])),
              );
          final derivation = maps(c['derivation']), support = maps(c['support']);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            fact('Cung Phu Thê:', '${c['branch']}'),
            fact('Chính tinh tại cung:', strings(c['majorLabels']).isEmpty ? 'Vô chính diệu' : strings(c['majorLabels']).join(' · ')),
            fact('Tứ Hóa tại cung:', strings(c['mutagens']).isEmpty ? 'Không ghi nhận trực tiếp' : strings(c['mutagens']).join(' · ')),
            if (opposite != null)
              fact('Tham khảo đối cung ${opposite['palace']}:', '${strings(opposite['stars']).join(' · ')}. Các sao này ở đối cung, không nằm tại Phu Thê.'),
            const SizedBox(height: 10),
            Text('Tượng nghĩa trong lá số', style: AppText.h3),
            const SizedBox(height: 6),
            if (derivation.isEmpty) const ReadingParagraph('Chưa có chú giải chính tinh đủ căn cứ.'),
            for (final d in derivation) ReadingParagraph('${d['star']}${d['borrowed'] == true ? ' · tham khảo đối cung' : ''}: ${d['meaning']}.'),
            if (support.isNotEmpty)
              TuViDetails(summary: 'Phụ tinh tại Phu Thê', children: [for (final s in support) ReadingParagraph('${s['star']}: ${s['meaning']}.')]),
            const SourceLine('Nghĩa sao dùng lại kho luận gốc 0.11.2. Tượng nghĩa là ngôn ngữ biểu tượng; lá số không xác định diện mạo, độ tuổi hay danh tính người bạn đời thật.'),
          ]);
        },
      ),
    ]);
  }
}
