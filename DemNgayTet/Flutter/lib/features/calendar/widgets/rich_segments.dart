import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/routes.dart';
import '../../../core/api/api_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/calendar_content.dart';

/// Mở đường dẫn lấy từ web: trang đã có trong app thì điều hướng nội bộ,
/// còn lại mở trình duyệt.
Future<void> openHref(BuildContext context, String href) async {
  final nav = Navigator.of(context);
  final vanNien = RegExp(r'^/lich-van-nien-(\d{4})$').firstMatch(href);
  if (vanNien != null) {
    nav.pushNamed(AppRoutes.vanNien, arguments: int.parse(vanNien.group(1)!));
    return;
  }
  if (href.startsWith('/tin-tuc/')) {
    nav.pushNamed(AppRoutes.newsDetail, arguments: href.substring('/tin-tuc/'.length));
    return;
  }
  const internal = {
    '/lich-am': AppRoutes.calendar,
    '/tet-2027': AppRoutes.tet2027,
    '/tien-tao': AppRoutes.tienTao,
    '/hai-loc-dau-xuan': AppRoutes.haiLoc,
    '/khai-but-dau-nam': AppRoutes.khaiBut,
    '/tin-tuc': AppRoutes.news,
  };
  final route = internal[href];
  if (route != null) {
    nav.pushNamed(route);
    return;
  }
  final uri = Uri.parse(href.startsWith('http') ? href : '${ApiConfig.siteUrl}$href');
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) throw Exception();
  } catch (_) {
    messenger?.showSnackBar(const SnackBar(content: Text('Không mở được liên kết.')));
  }
}

/// Đoạn văn có chữ đậm và đường dẫn, dựng từ các mảnh [Seg] trích từ web.
class RichSegments extends StatefulWidget {
  const RichSegments(this.segments, {super.key, this.style, this.textAlign});

  final List<Seg> segments;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  State<RichSegments> createState() => _RichSegmentsState();
}

class _RichSegmentsState extends State<RichSegments> {
  final _recognizers = <TapGestureRecognizer>[];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear(); // recognizer phải tự huỷ, nên dựng lại mỗi lần build
    final base = widget.style ?? AppText.body;
    return Text.rich(
      TextSpan(
        children: [
          for (final s in widget.segments)
            if (s.href == null)
              TextSpan(text: s.text, style: s.bold ? TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink) : null)
            else
              TextSpan(
                text: s.text,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.primaryDark,
                ),
                recognizer: () {
                  final r = TapGestureRecognizer()..onTap = () => openHref(context, s.href!);
                  _recognizers.add(r);
                  return r;
                }(),
              ),
        ],
      ),
      style: base,
      textAlign: widget.textAlign,
    );
  }
}
