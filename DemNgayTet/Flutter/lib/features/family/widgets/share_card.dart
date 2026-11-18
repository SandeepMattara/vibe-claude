import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../models/family_models.dart';

/// RepaintBoundary card → PNG → share_plus
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.event, this.solarDate});

  final FamilyEvent event;
  final DateTime? solarDate;

  static final _repaintKey = GlobalKey();

  /// Launch share sheet with a PNG of the event card.
  static Future<void> share(BuildContext context, {required FamilyEvent event, DateTime? solarDate}) async {
    // Show dialog with card preview.
    await showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => _ShareDialog(event: event, solarDate: solarDate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = event;
    final solarText = solarDate != null
        ? '${solarDate!.day}/${solarDate!.month}/${solarDate!.year}'
        : '';
    final lunarText = '${e.dateDay}/${e.dateMonth}${e.dateLeap ? ' nhuận' : ''}';

    return Container(
      width: 320,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            e.type.color.withValues(alpha: .85),
            e.type.color.withValues(alpha: .95),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(e.type.icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.type.nameVi, style: AppText.sans(size: 12, color: Colors.white70)),
                    Text(e.title, style: AppText.sans(size: 18, weight: FontWeight.w800, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _dateRow(Icons.brightness_2_outlined, 'Âm lịch', lunarText),
          if (solarText.isNotEmpty) ...[
            const SizedBox(height: 8),
            _dateRow(Icons.calendar_today_outlined, 'Dương lịch', solarText),
          ],
          if (e.location != null) ...[
            const SizedBox(height: 8),
            _dateRow(Icons.location_on_outlined, 'Địa điểm', e.location!),
          ],
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: Text('Sắp Tết · Đếm Ngày Tết', style: AppText.sans(size: 11, color: Colors.white60)),
          ),
        ],
      ),
    );
  }

  Widget _dateRow(IconData icon, String label, String value) => Row(
    children: [
      Icon(icon, size: 15, color: Colors.white70),
      const SizedBox(width: 6),
      Text('$label: ', style: AppText.sans(size: 13, color: Colors.white70)),
      Expanded(child: Text(value, style: AppText.sans(size: 13, weight: FontWeight.w700, color: Colors.white))),
    ],
  );
}

class _ShareDialog extends StatefulWidget {
  const _ShareDialog({required this.event, this.solarDate});

  final FamilyEvent event;
  final DateTime? solarDate;

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final _key = GlobalKey();
  bool _sharing = false;

  Future<void> _doShare() async {
    setState(() => _sharing = true);
    try {
      final boundary = _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      final tmp = await getTemporaryDirectory();
      final file = File('${tmp.path}/saptet_event.png');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      Navigator.pop(context);
      await Share.shareXFiles([XFile(file.path)], text: widget.event.title);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: _key,
            child: ShareCard(event: widget.event, solarDate: widget.solarDate),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Đóng'),
              ),
              const SizedBox(width: 16),
              FilledButton.icon(
                icon: _sharing
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.share),
                label: const Text('Chia sẻ'),
                onPressed: _sharing ? null : _doShare,
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primaryDark),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
