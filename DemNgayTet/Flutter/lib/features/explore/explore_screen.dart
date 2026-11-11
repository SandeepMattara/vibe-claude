import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/widgets/app_widgets.dart';
import '../home/home_catalog.dart';
import '../home/widgets/experience_card.dart';

/// Tab "Khám phá": toàn bộ trải nghiệm của hai website, gom theo nhóm
/// (tương ứng phần chân trang của locdaunam.com + mục Tử Vi).
class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  static const _groups = [
    ('Nghi lễ đầu xuân', [...HomeCatalog.featured, ...HomeCatalog.ritual]),
    ('Trò chơi & giải trí', HomeCatalog.play),
    ('Tử Vi Đẩu Số & Bát Tự', HomeCatalog.tuVi),
    ('Về ứng dụng', HomeCatalog.info),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Khám phá')),
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 40),
        children: [
          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PageIntro(
                  eyebrow: 'Mang Tết đến gần hơn',
                  title: 'Chọn một trải nghiệm.',
                  description: 'Giữ lại một khoảnh khắc.',
                ),
                for (final (title, items) in _groups) ...[
                  const SizedBox(height: 28),
                  SectionHeader(title: title),
                  const SizedBox(height: 14),
                  AdaptiveGrid(
                    minTile: 320,
                    maxColumns: 3,
                    children: [for (final e in items) ExperienceCard(e)],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
