import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import '../news/widgets/content_blocks.dart';
import 'data/about_repository.dart';

/// Chính sách quyền riêng tư — clone trang `/chinh-sach-quyen-rieng-tu`.
///
/// Văn bản lấy nguyên văn từ web; vài câu chỉ đúng với website được chỉnh cho
/// ngữ cảnh ứng dụng trong `crawler/about_crawl.py` (bảng APP_EDITS).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AboutData>(
      future: AboutRepository.load(),
      builder: (context, snap) {
        final page = snap.data?.privacy;
        return AppPage(
          title: 'Chính sách quyền riêng tư',
          reading: true,
          children: [
            if (page == null)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (page.blocks.isEmpty)
              const ErrorRetry(message: 'Chưa tải được nội dung chính sách.')
            else ...[
              PageIntro(eyebrow: page.eyebrow, title: page.title),
              if (page.updated.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(page.updated, style: AppText.caption.copyWith(fontSize: 13.5)),
              ],
              const SizedBox(height: 24),
              ContentBlocks(page.blocks),
            ],
          ],
        );
      },
    );
  }
}
