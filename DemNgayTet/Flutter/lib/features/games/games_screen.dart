// Màn "Trò chơi dân gian" — clone trang /tro-choi-dan-gian. Nội dung đọc từ
// `assets/games/games.json` (trích bởi `crawler/games_extract.py`).
import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/games_content.dart';
import 'widgets/caro_board.dart';

class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  late Future<GamesContent> _future = GamesContent.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GamesContent>(
      future: _future,
      builder: (context, snap) {
        final c = snap.data;
        return AppPage(
          title: 'Trò chơi dân gian',
          children: [
            if (snap.hasError)
              ErrorRetry(
                message: 'Không tải được danh sách trò chơi.',
                onRetry: () => setState(() => _future = GamesContent.load()),
              )
            else if (c == null)
              Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else ...[
              PageIntro(eyebrow: c.index.eyebrow, title: c.index.title, description: c.index.intro),
              const SizedBox(height: 22),
              AdaptiveGrid(
                minTile: 340,
                maxColumns: 2,
                gap: 16,
                children: [for (final card in c.cards) _GameCard(card)],
              ),
              if (c.disclaimer.isNotEmpty) ...[
                const SizedBox(height: 22),
                DisclaimerNote(c.disclaimer),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard(this.data);

  final GameCardData data;

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.pushNamed(context, data.href);
    final artSize = Responsive.value(context, phone: 104.0, tablet: 132.0);
    // Web dùng SVG cho bàn caro; app vẽ lại bằng canvas, ảnh còn lại lấy từ asset đã tải.
    final Widget art = data.image.endsWith('.svg')
        ? const CaroArt()
        : ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset('assets/games${data.image}', fit: BoxFit.cover),
          );
    return AppCard(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: artSize, height: artSize, child: art),
              const Spacer(),
              Text(
                data.number,
                style: AppText.serif(size: 34, color: AppColors.lineStrong, style: FontStyle.italic),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Eyebrow(data.tag),
          const SizedBox(height: 6),
          Text(data.title, style: AppText.h1),
          const SizedBox(height: 8),
          Text(data.description, style: AppText.body),
          const SizedBox(height: 16),
          PrimaryButton(label: data.cta, icon: Icons.arrow_forward, onPressed: open),
        ],
      ),
    );
  }
}
