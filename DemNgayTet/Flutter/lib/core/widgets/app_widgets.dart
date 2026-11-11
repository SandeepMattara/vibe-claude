import 'package:flutter/material.dart';

import '../layout/responsive.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Nhãn nhỏ viết hoa có vạch kẻ phía trước ("—— MỘT THẺ ĐẦU XUÂN").
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color, this.showRule = false});

  final String text;
  final Color? color;
  final bool showRule;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primaryDark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showRule) ...[
          Container(width: 28, height: 1, color: c),
          const SizedBox(width: 10),
        ],
        Flexible(child: Text(text.toUpperCase(), style: AppText.eyebrow.copyWith(color: c))),
      ],
    );
  }
}

/// Đầu trang feature: nhãn + tiêu đề serif lớn + mô tả + vạch nhấn.
class PageIntro extends StatelessWidget {
  const PageIntro({
    super.key,
    required this.eyebrow,
    required this.title,
    this.description,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final big = Responsive.isTablet(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow, showRule: true),
        SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(child: Text(title, style: AppText.serif(size: big ? 40 : 30, height: 1.12))),
            if (trailing != null) ...[SizedBox(width: 10), trailing!],
          ],
        ),
        if (description != null) ...[
          SizedBox(height: 10),
          Text(description!, style: AppText.body.copyWith(fontSize: big ? 17 : 15)),
        ],
        SizedBox(height: 16),
        Stack(children: [
          Container(height: 1, color: AppColors.line),
          Container(height: 2, width: 56, color: AppColors.primaryDeep),
        ]),
      ],
    );
  }
}

/// Tiêu đề khối trong trang.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, this.eyebrow, required this.title, this.action});

  final String? eyebrow;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[Eyebrow(eyebrow!), SizedBox(height: 6)],
              Text(title, style: Responsive.isTablet(context) ? AppText.h1 : AppText.h2),
            ],
          ),
        ),
        ?action,
      ],
    );
  }
}

/// Thẻ nền trắng viền mảnh — khối nội dung cơ bản của app.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = 18,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? AppColors.line),
    );
    return Material(
      color: color ?? AppColors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Nút chính: nền vàng, chữ nâu đậm, bo tròn.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
    this.large = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.onPrimary),
          )
        else if (icon != null)
          Icon(icon, size: large ? 22 : 19),
        if (loading || icon != null) const SizedBox(width: 10),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    );
    return FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColors.line,
        disabledForegroundColor: AppColors.inkMuted,
        minimumSize: Size(0, large ? 58 : 50),
        padding: EdgeInsets.symmetric(horizontal: large ? 34 : 24),
        shape: const StadiumBorder(),
        textStyle: AppText.sans(size: large ? 18 : 15.5, weight: FontWeight.w700),
        elevation: 0,
      ),
      child: child,
    );
  }
}

/// Nút phụ: viền mảnh, nền trong suốt.
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, required this.onPressed, this.icon, this.expand = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: BorderSide(color: AppColors.lineStrong),
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: const StadiumBorder(),
        textStyle: AppText.sans(size: 15.5, weight: FontWeight.w700),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

/// Khung trang con chuẩn: app bar có nút quay lại + thân cuộn, canh giữa trên iPad.
///
/// Dùng [reading] cho trang dạng bài viết/form (cột hẹp 720).
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.reading = false,
    this.actions,
    this.bottomBar,
    this.controller,
  });

  final String title;
  final List<Widget> children;
  final bool reading;
  final List<Widget>? actions;
  final Widget? bottomBar;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      bottomNavigationBar: bottomBar,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          controller: controller,
          padding: const EdgeInsets.only(top: 16, bottom: 40),
          child: ContentFrame(
            maxWidth: reading ? Responsive.readingWidth : Responsive.pageWidth,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ),
    );
  }
}

/// Ghi chú nhỏ cuối trang ("mang tính giải trí, suy ngẫm").
class DisclaimerNote extends StatelessWidget {
  const DisclaimerNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: AppColors.primaryDark),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.caption.copyWith(color: AppColors.inkSoft))),
        ],
      ),
    );
  }
}

/// Trạng thái lỗi có nút thử lại.
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      borderColor: AppColors.bad.withValues(alpha: .35),
      child: Column(
        children: [
          Icon(Icons.error_outline, color: AppColors.bad, size: 28),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: AppText.body),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            GhostButton(label: 'Thử lại', icon: Icons.refresh, onPressed: onRetry),
          ],
        ],
      ),
    );
  }
}
