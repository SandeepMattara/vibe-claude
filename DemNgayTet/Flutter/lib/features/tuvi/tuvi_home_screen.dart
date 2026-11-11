import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'chart/chart_screen.dart';
import 'data/tuvi_session.dart';
import 'engine/tuvi_engine.dart';
import 'reading/reading_screen.dart';
import 'tuvi_privacy_screen.dart';
import 'widgets/birth_form.dart';

/// Tab gốc "Tử Vi" — trang chủ của tuvi-ai-three.vercel.app (home.html `#home`): hero, biểu mẫu
/// "Lập lá số ngay" và lối vào các mục. Không có nút quay lại (nằm trong AppShell).
/// Bỏ "Tải ảnh lá số để luận" (OCR) — ngoài phạm vi app.
class TuViHomeScreen extends StatefulWidget {
  const TuViHomeScreen({super.key});

  @override
  State<TuViHomeScreen> createState() => _TuViHomeScreenState();
}

class _TuViHomeScreenState extends State<TuViHomeScreen> {
  @override
  void initState() {
    super.initState();
    // Nạp bộ luận (~1,5 MB JS) sau khung hình đầu để tab mở ngay.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 400), () => TuViEngine.instance.ensureLoaded().catchError((_) {}));
    });
  }

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  /// Điều hướng các màn hình cần lá số. Nếu chưa có → snackbar nhắc nhập.
  void _pushChart(Widget page) {
    if (TuViSession.instance.result != null) {
      _push(page);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Hãy nhập thông tin sinh và lập lá số trước nhé ✦'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Lập ngay',
            onPressed: () {
              // Cuộn lên đầu để user thấy form
              Scrollable.ensureVisible(context, alignment: 0, duration: const Duration(milliseconds: 400));
            },
          ),
        ),
      );
    }
  }

  void _pushNamedChart(String route) {
    if (TuViSession.instance.result != null) {
      Navigator.pushNamed(context, route);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy nhập thông tin sinh và lập lá số trước nhé ✦'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = Responsive.isWide(context);
    final hero = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Eyebrow('Tử Vi Đẩu Số • Bát Tự • Cổ học phương Đông', color: AppColors.onPrimary),
        const SizedBox(height: 10),
        Text('Lập lá số Tử Vi & Bát Tự', style: AppText.serif(size: Responsive.isTablet(context) ? 38 : 30, color: AppColors.onPrimary, height: 1.15)),
        const SizedBox(height: 10),
        Text('Nhập thông tin sinh để tạo lá số 12 cung Tử Vi và phân tích Bát Tự (Tứ Trụ) chi tiết, dễ hiểu.',
            style: AppText.sans(size: 15.5, color: AppColors.onPrimary)),
        const SizedBox(height: 10),
        Text('✦ Thấu hiểu bản thân • Chiêm nghiệm cuộc đời', style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.onPrimary)),
      ]),
    );
    final form = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Nhập thông tin sinh', style: AppText.h2),
        Text('Hệ thống tính sao từ thư viện, không tự suy đoán', style: AppText.caption),
        const SizedBox(height: 16),
        BirthForm(onDone: () => _push(const ChartScreen())),
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: TuViSession.instance,
          builder: (context, _) {
            final s = TuViSession.instance;
            final input = s.input;
            if (input == null || s.isSaved(input)) return const SizedBox.shrink();
            return Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => s.saveProfile(input),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('Lưu hồ sơ này trên máy'),
              ),
            );
          },
        ),
      ]),
    );
    final entries = [
      _Entry('☯', 'Lá số', 'Lưới 12 cung, sao, Tứ Hóa và Bát Tự', () => _pushChart(const ChartScreen())),
      _Entry('✦', 'Luận giải', '12 lĩnh vực, 14 chủ đề Bát Tự, đủ 12 cung và vận hạn', () => _pushChart(const ReadingScreen())),
      _Entry('♡', 'Bạn đời', 'Cung Phu Thê và kết hợp lá số hai người', () => _pushNamedChart(AppRoutes.banDoi)),
      _Entry('日', 'Lịch ngày tốt', 'Xem lịch chung · Đối chiếu riêng khi đã có lá số', () => Navigator.pushNamed(context, AppRoutes.ngayTot)),
      _Entry('籤', 'Xin xăm online', 'Lắc ống quẻ · Rút một que · Đọc lời giải', () => Navigator.pushNamed(context, AppRoutes.xinXam)),
    ];
    final features = [
      ('☯', 'Tử Vi Đẩu Số', '12 cung, chính tinh, phụ tinh, Tứ Hóa và vận hạn.', () => _pushChart(const ChartScreen())),
      ('八', 'Bát Tự – Tứ Trụ', '14 chủ đề về Nhật Chủ, tiết khí, tàng can, Thập Thần, quan hệ can chi, đại vận và các lĩnh vực đời sống.', () => _pushChart(const ChartScreen())),
      ('✦', 'Luận giải theo lá số', 'Giải nghĩa theo quy tắc sao, cung và Bát Tự.', () => _pushChart(const ReadingScreen())),
      ('♡', 'Bạn đời theo lá số', 'Tượng nghĩa cung Phu Thê và bài đọc kết hợp hai lá số.', () => _pushNamedChart(AppRoutes.banDoi)),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Tử Vi')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 12, bottom: 40),
          child: ContentFrame(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: hero),
                  const SizedBox(width: 20),
                  Expanded(child: form),
                ])
              else ...[hero, const SizedBox(height: 16), ConstrainedBox(constraints: const BoxConstraints(maxWidth: Responsive.readingWidth), child: form)],
              const SizedBox(height: 24),
              const SectionHeader(eyebrow: 'Các mục', title: 'Khám phá lá số'),
              const SizedBox(height: 12),
              AdaptiveGrid(minTile: 300, children: [for (final e in entries) e]),
              const SizedBox(height: 24),
              AdaptiveGrid(minTile: 260, children: [
                for (final (ic, t, d, fn) in features)
                  _Entry(ic, t, d, fn),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry(this.icon, this.title, this.subtitle, this.onTap);

  final String icon, title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.bgAlt, borderRadius: BorderRadius.circular(14)),
          child: Text(icon, style: AppText.serif(size: 20, color: AppColors.primaryDark, height: 1)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.sans(size: 16, weight: FontWeight.w700)),
            Text(subtitle, style: AppText.caption),
          ]),
        ),
        Icon(Icons.arrow_forward_ios, size: 16, color: AppColors.inkMuted),
      ]),
    );
  }
}
