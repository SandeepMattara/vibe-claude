import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../google/google_calendar.dart';

/// Hỏi trước khi mở Meet. Trên Android, link Meet do Gmail mở và Gmail luôn bắt chọn
/// tài khoản (bỏ qua `authuser`), màn đó không chạm ra ngoài để đóng được — nên cho
/// người dùng biết chọn tài khoản nào và có nút Huỷ ngay trong app.
Future<void> openMeet(BuildContext context, GEvent event) async {
  final url = event.meetUrl ?? event.meetLink;
  if (url == null) return;
  final account = event.accountName;
  final go = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.videocam_outlined, color: AppColors.primaryDark),
              const SizedBox(width: 10),
              Expanded(child: Text('Tham gia Google Meet', style: AppText.h3)),
            ]),
            const SizedBox(height: 10),
            Text(event.title, style: AppText.sans(size: 15, weight: FontWeight.w600)),
            if (account != null && account.contains('@')) ...[
              const SizedBox(height: 12),
              Text('Nếu được hỏi tài khoản, hãy chọn:', style: AppText.caption),
              const SizedBox(height: 4),
              Text(account, style: AppText.sans(size: 15, weight: FontWeight.w700, color: AppColors.primaryDark)),
            ],
            const SizedBox(height: 6),
            Text('Muốn thoát màn chọn tài khoản: vuốt từ mép trái màn hình (quay lại).', style: AppText.caption),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Mở Meet', icon: Icons.open_in_new, onPressed: () => Navigator.pop(ctx, true)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: GhostButton(
                  label: 'Sao chép link',
                  icon: Icons.copy,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: event.meetLink ?? url));
                    Navigator.pop(ctx, false);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã sao chép link Meet')));
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: GhostButton(label: 'Huỷ', onPressed: () => Navigator.pop(ctx, false))),
            ]),
          ],
        ),
      ),
    ),
  );
  if (go == true) {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
}
