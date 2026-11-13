import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import '../calendar/data/calendar_filter.dart';

/// Gợi ý thêm widget màn hình chính: thẻ trong tab Lịch âm + trang hướng dẫn.
class WidgetPromo extends ChangeNotifier {
  WidgetPromo._();
  static final instance = WidgetPromo._();

  static const _launchKey = 'widget_promo.launches';
  static const _dismissKey = 'widget_promo.dismissed';
  static const _channel = MethodChannel('dem_ngay_tet/widgets');

  int _launches = 0;
  bool _dismissed = false;

  /// Tăng mỗi lần launcher Android báo widget đã được đặt (callback của requestPinAppWidget).
  final pinned = ValueNotifier<int>(0);

  /// Không làm phiền lần mở app đầu tiên: hiện từ lần thứ 2, hoặc ngay khi đã bật lịch
  /// (lúc đó widget có sự kiện để xem). Đã tắt / đã thêm thì thôi.
  static bool shouldShowFor({required int launches, required bool dismissed, required bool calendarsOn}) =>
      !dismissed && (launches >= 2 || calendarsOn);

  bool get shouldShow =>
      !const bool.fromEnvironment('SCREENSHOT') &&
      shouldShowFor(
        launches: _launches,
        dismissed: _dismissed,
        calendarsOn: CalendarFilter.instance.selectedIds.isNotEmpty,
      );

  /// Gọi một lần khi mở app: đếm số lần mở.
  Future<void> load() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'pinned') {
        await dismiss();
        pinned.value++;
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      _launches = (prefs.getInt(_launchKey) ?? 0) + 1;
      _dismissed = prefs.getBool(_dismissKey) ?? false;
      await prefs.setInt(_launchKey, _launches);
    } catch (_) {}
  }

  Future<void> dismiss() async {
    if (_dismissed) return;
    _dismissed = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_dismissKey, true);
    } catch (_) {}
  }

  /// Android: trang thông tin ứng dụng (bật quyền "Lối tắt trên màn hình chính").
  Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  /// Android: gửi yêu cầu ghim widget. false nếu launcher không hỗ trợ ghim.
  /// true chưa chắc đã hiện hộp thoại — vivo/Xiaomi/Oppo chặn khi chưa bật quyền lối tắt.
  Future<bool> pin(String kind) async {
    try {
      return await _channel.invokeMethod<bool>('pin', {'kind': kind}) ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// Thẻ gợi ý dưới lưới tháng.
class WidgetPromoCard extends StatelessWidget {
  const WidgetPromoCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      borderColor: AppColors.lineStrong,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.widgets_outlined, color: AppColors.onPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lịch âm ngay màn hình chính', style: AppText.sans(size: 15, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Thêm widget để xem ngày âm, sự kiện và số ngày tới Tết mà không cần mở app.',
                  style: AppText.caption,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    PrimaryButton(
                      label: Platform.isAndroid ? 'Thêm widget' : 'Xem cách thêm',
                      icon: Icons.add,
                      onPressed: () => showWidgetGuide(context),
                    ),
                    TextButton(
                      onPressed: WidgetPromo.instance.dismiss,
                      child: Text('Để sau', style: AppText.sans(size: 13.5, color: AppColors.inkSoft)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Đóng',
            visualDensity: VisualDensity.compact,
            onPressed: WidgetPromo.instance.dismiss,
            icon: Icon(Icons.close, size: 20, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// Trang hướng dẫn: Android ghim thẳng widget, iOS (không cho app tự thêm) hiện các bước.
Future<void> showWidgetGuide(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _WidgetGuide(),
  );
}

class _WidgetGuide extends StatefulWidget {
  const _WidgetGuide();

  @override
  State<_WidgetGuide> createState() => _WidgetGuideState();
}

enum _PinState { idle, requested, unsupported }

class _WidgetGuideState extends State<_WidgetGuide> {
  var _state = _PinState.idle;

  @override
  void initState() {
    super.initState();
    WidgetPromo.instance.pinned.addListener(_onPinned);
  }

  @override
  void dispose() {
    WidgetPromo.instance.pinned.removeListener(_onPinned);
    super.dispose();
  }

  /// Launcher báo đã đặt widget → đóng trang, báo thành công.
  void _onPinned() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(content: Text('Đã thêm widget ra màn hình chính.')));
  }

  Future<void> _pin(String kind) async {
    final ok = await WidgetPromo.instance.pin(kind);
    // Không đóng trang: nếu launcher chặn (không hiện hộp thoại) người dùng vẫn thấy hướng dẫn.
    if (mounted) setState(() => _state = ok ? _PinState.requested : _PinState.unsupported);
  }

  Widget _pinHint() {
    final requested = _state == _PinState.requested;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            requested
                ? 'Không thấy hộp thoại xác nhận? Máy (vivo, Xiaomi, Oppo…) đang chặn quyền "Lối tắt trên màn hình chính". Bật quyền này cho Sắp Tết rồi bấm Thêm lại, hoặc thêm thủ công theo các bước bên dưới.'
                : 'Máy chưa hỗ trợ thêm tự động — làm theo các bước bên dưới.',
            style: AppText.sans(size: 13, color: AppColors.ink, height: 1.4),
          ),
          if (requested) ...[
            const SizedBox(height: 8),
            GhostButton(
              label: 'Mở cài đặt ứng dụng',
              icon: Icons.settings_outlined,
              onPressed: WidgetPromo.instance.openAppSettings,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final android = Platform.isAndroid;
    final steps = android
        ? const [
            'Giữ ngón tay vào chỗ trống trên màn hình chính.',
            'Chọn "Tiện ích" (Widgets).',
            'Tìm "Sắp Tết", giữ và kéo widget ra màn hình.',
          ]
        : const [
            'Giữ ngón tay vào chỗ trống trên màn hình chính đến khi biểu tượng rung.',
            'Bấm "Sửa" ở góc trên → "Thêm tiện ích".',
            'Tìm "Sắp Tết", chọn cỡ nhỏ hoặc lớn rồi bấm "Thêm tiện ích".',
          ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Widget màn hình chính', style: AppText.h2),
            const SizedBox(height: 6),
            Text('Xem lịch âm và số ngày tới Tết ngay khi mở máy.', style: AppText.body),
            const SizedBox(height: 16),
            _KindTile(
              mock: const _LargeMock(),
              title: 'Lịch tháng (lớn)',
              desc: 'Ngày âm, thời tiết, chấm sự kiện. Chạm mũi tên để đổi tháng, chạm ngày để xem sự kiện.',
              onAdd: android ? () => _pin('large') : null,
            ),
            const SizedBox(height: 10),
            _KindTile(
              mock: const _SmallMock(),
              title: 'Đếm ngày Tết (nhỏ)',
              desc: 'Ngày âm hôm nay, số ngày tới Tết, thời tiết và sự kiện hôm nay.',
              onAdd: android ? () => _pin('small') : null,
            ),
            if (_state != _PinState.idle) ...[
              const SizedBox(height: 12),
              _pinHint(),
            ],
            const SizedBox(height: 18),
            Text(android ? 'Hoặc tự thêm:' : 'Cách thêm:', style: AppText.sans(size: 14, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final (i, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: AppColors.primary,
                      child: Text('${i + 1}', style: AppText.sans(size: 12, weight: FontWeight.w700, color: AppColors.onPrimary)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(s, style: AppText.body)),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'Muốn widget hiện lịch họp: bật lịch trong Cài đặt → Lịch & sự kiện.',
              style: AppText.caption,
            ),
            if (!android) ...[
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Đã hiểu',
                expand: true,
                onPressed: () {
                  WidgetPromo.instance.dismiss();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KindTile extends StatelessWidget {
  const _KindTile({required this.mock, required this.title, required this.desc, this.onAdd});

  final Widget mock;
  final String title;
  final String desc;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          mock,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.sans(size: 15, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(desc, style: AppText.caption),
                if (onAdd != null) ...[
                  const SizedBox(height: 8),
                  PrimaryButton(label: 'Thêm', icon: Icons.add, onPressed: onAdd),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ảnh minh hoạ widget lớn: tiêu đề tháng + lưới ngày, ô hôm nay tô màu.
class _LargeMock extends StatelessWidget {
  const _LargeMock();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: AppColors.bgAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 5, width: 30, color: AppColors.ink.withValues(alpha: 0.6)),
          const SizedBox(height: 5),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var r = 0; r < 5; r++)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var c = 0; c < 7; c++)
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: r == 2 && c == 3 ? AppColors.primaryDeep : AppColors.inkMuted.withValues(alpha: 0.45),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ảnh minh hoạ widget nhỏ: ngày âm lớn + nhãn đếm ngược.
class _SmallMock extends StatelessWidget {
  const _SmallMock();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        color: AppColors.bgAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('5', style: AppText.serif(size: 26).copyWith(color: AppColors.primaryDeep, height: 1)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(6)),
            child: Text('84 ngày', style: AppText.sans(size: 9, weight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }
}
