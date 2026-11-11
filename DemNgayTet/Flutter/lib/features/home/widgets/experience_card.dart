import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../home_catalog.dart';

/// Thẻ trải nghiệm: ảnh tròn + nhãn + tiêu đề + mô tả (giống thẻ ở trang chủ web).
class ExperienceCard extends StatelessWidget {
  const ExperienceCard(this.item, {super.key});

  final Experience item;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => item.open(context),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Thumb(item),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow(item.eyebrow),
                const SizedBox(height: 6),
                Text(item.title, style: AppText.serif(size: 19, height: 1.2)),
                const SizedBox(height: 6),
                Text(item.description, style: AppText.body.copyWith(fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.item);

  final Experience item;

  @override
  Widget build(BuildContext context) {
    const size = 52.0;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: AppColors.bgAlt, shape: BoxShape.circle),
      child: Icon(item.icon ?? Icons.auto_awesome, color: AppColors.primaryDark, size: 26),
    );
    if (item.image == null) return fallback;
    return ClipOval(
      child: Image.asset(
        item.image!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
