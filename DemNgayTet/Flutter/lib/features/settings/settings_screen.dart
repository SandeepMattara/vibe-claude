import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/app_widgets.dart';
import '../widget_promo/widget_promo.dart';
import 'calendar_accounts_panel.dart';

/// Cài đặt: giao diện sáng/tối.
///
/// Vừa là một mục của menu chính (không có nút quay lại), vừa mở được bằng route.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Truyền `--dart-define=APP_VERSION=x.y.z` khi build; chưa dùng package đọc phiên bản.
  static const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Cài đặt',
      reading: true,
      children: [
        const _Group(title: 'Giao diện', children: [_ThemePicker()]),
        const SizedBox(height: 24),
        // Gập lại mặc định: danh sách tài khoản lịch khá dài, mà người dùng chỉ
        // mở ra khi cần bật/tắt một lịch nào đó.
        const _Group(
          title: 'Lịch & sự kiện',
          collapsible: true,
          children: [CalendarAccountsPanel()],
        ),
        const SizedBox(height: 24),
        _Group(
          title: 'Widget',
          children: [
            ListTile(
              leading: Icon(Icons.widgets_outlined, color: AppColors.primaryDark),
              title: Text('Widget màn hình chính', style: AppText.sans(size: 15.5, weight: FontWeight.w600)),
              subtitle: Text('Lịch tháng và đếm ngày Tết ngoài màn hình chính', style: AppText.caption),
              trailing: Icon(Icons.chevron_right, color: AppColors.inkMuted),
              onTap: () => showWidgetGuide(context),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const DisclaimerNote(
          'Mọi lời luận (tarot, quẻ, tử vi) được tạo ngay trên thiết bị, chỉ mang tính giải trí và suy ngẫm. '
          'Lịch âm dương tính theo giờ Việt Nam.',
        ),
      ],
    );
  }
}

/// Nhóm cài đặt. [collapsible] = true thì tiêu đề bấm được và nhóm **đóng sẵn**
/// — nội dung chỉ dựng khi mở, nên nhóm nặng (vd danh sách lịch của máy) không
/// tốn gì lúc vào màn.
class _Group extends StatefulWidget {
  const _Group({
    required this.title,
    required this.children,
    this.collapsible = false,
  });

  final String title;
  final List<Widget> children;
  final bool collapsible;

  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> {
  late bool _open = !widget.collapsible;

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Eyebrow(widget.title)),
          if (widget.collapsible)
            Icon(
              _open ? Icons.expand_less : Icons.expand_more,
              size: 20,
              color: AppColors.inkMuted,
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.collapsible)
          Semantics(
            button: true,
            expanded: _open,
            label: widget.title,
            excludeSemantics: true,
            child: InkWell(
              onTap: () => setState(() => _open = !_open),
              child: header,
            ),
          )
        else
          header,
        if (_open)
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, c) in widget.children.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 56, color: AppColors.line),
                  c,
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Chọn Theo hệ thống / Sáng (vàng) / Tối (xanh đen) và hàng màu tuỳ chọn.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker();

  static const _options = [
    (AppThemeChoice.system, Icons.brightness_auto_outlined, 'Tự đổi theo cài đặt của máy'),
    (AppThemeChoice.light, Icons.light_mode_outlined, 'Tông vàng, chữ đen'),
    (AppThemeChoice.dark, Icons.dark_mode_outlined, 'Tông xanh đen, chữ trắng'),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeChoice>(
      valueListenable: ThemeController.choice,
      builder: (context, choice, _) => Column(
        children: [
          RadioGroup<AppThemeChoice>(
            groupValue: choice,
            onChanged: (c) => ThemeController.set(c ?? AppThemeChoice.system),
            child: Column(
              children: [
                for (final (i, (c, icon, hint)) in _options.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 56, color: AppColors.line),
                  RadioListTile<AppThemeChoice>(
                    value: c,
                    controlAffinity: ListTileControlAffinity.trailing,
                    activeColor: AppColors.primaryDeep,
                    secondary: Icon(icon, color: AppColors.primaryDark),
                    title: Text(c.label, style: AppText.sans(size: 15.5, weight: FontWeight.w600)),
                    subtitle: Text(hint, style: AppText.caption),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, indent: 56, color: AppColors.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.palette_outlined, color: AppColors.primaryDark),
                    const SizedBox(width: 16),
                    Text('Màu tuỳ chọn', style: AppText.sans(size: 15.5, weight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 12),
                // Xuống dòng tự động khi thêm màu hoặc màn hình hẹp.
                Padding(
                  padding: const EdgeInsets.only(left: 40),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      for (final c in AppThemeChoice.custom) _Swatch(choice: c, selected: c == choice),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chấm màu tròn; chạm để đổi sang theme đó.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.choice, required this.selected});

  final AppThemeChoice choice;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = choice.palette(platformDark: false);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Màu ${choice.label}',
      child: InkResponse(
        onTap: () => ThemeController.set(choice),
        radius: 26,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: selected ? AppColors.ink : AppColors.line, width: selected ? 2.5 : 1),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.primary),
            child: selected ? Icon(Icons.check, size: 18, color: p.onPrimary) : null,
          ),
        ),
      ),
    );
  }
}
