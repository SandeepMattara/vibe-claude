import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_palette.dart';
import 'settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: const [
          _SectionTitle('Giao diện'),
          _Section(child: _ThemePicker()),
          SizedBox(height: 20),
          _SectionTitle('Ngày mới'),
          _Section(child: _ResetTimeTile()),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: context.palette.primaryDark,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// Khối bo góc nền surface, viền line (giống thẻ cài đặt bên Sắp Tết).
class _Section extends StatelessWidget {
  const _Section({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: child,
    );
  }
}

/// Theo hệ thống / Sáng (vàng) / Tối (xanh đen) và hàng chấm màu tuỳ chọn.
class _ThemePicker extends ConsumerWidget {
  const _ThemePicker();

  static const _options = [
    (
      AppThemeChoice.system,
      Icons.brightness_auto_outlined,
      'Tự đổi theo cài đặt của máy',
    ),
    (AppThemeChoice.light, Icons.light_mode_outlined, 'Tông vàng, chữ đen'),
    (AppThemeChoice.dark, Icons.dark_mode_outlined, 'Tông xanh đen, chữ trắng'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final choice = ref.watch(settingsProvider.select((s) => s.theme));
    final notifier = ref.read(settingsProvider.notifier);
    return Column(
      children: [
        RadioGroup<AppThemeChoice>(
          groupValue: choice,
          onChanged: (c) => notifier.setTheme(c ?? AppThemeChoice.system),
          child: Column(
            children: [
              for (final (i, (c, icon, hint)) in _options.indexed) ...[
                if (i > 0) Divider(height: 1, indent: 56, color: p.line),
                RadioListTile<AppThemeChoice>(
                  value: c,
                  controlAffinity: ListTileControlAffinity.trailing,
                  activeColor: p.primaryDeep,
                  secondary: Icon(icon, color: p.primaryDark),
                  title: Text(
                    c.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(hint, style: TextStyle(color: p.inkSoft)),
                ),
              ],
            ],
          ),
        ),
        Divider(height: 1, indent: 56, color: p.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.palette_outlined, color: p.primaryDark),
                  const SizedBox(width: 16),
                  const Text(
                    'Màu tuỳ chọn',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 40),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    for (final c in AppThemeChoice.custom)
                      _Swatch(
                        choice: c,
                        selected: c == choice,
                        onTap: () => notifier.setTheme(c),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Chấm màu tròn; chạm để đổi sang theme đó.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final AppThemeChoice choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final current = context.palette;
    final p = choice.palette(platformDark: false);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Màu ${choice.label}',
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? current.ink : current.line,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.primary),
            child: selected
                ? Icon(Icons.check, size: 18, color: p.onPrimary)
                : null,
          ),
        ),
      ),
    );
  }
}

/// Giờ bắt đầu ngày mới (GMT+7). Mặc định 00:00.
class _ResetTimeTile extends ConsumerWidget {
  const _ResetTimeTile();

  static String _fmt(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final minutes = ref.watch(settingsProvider.select((s) => s.resetMinutes));
    final notifier = ref.read(settingsProvider.notifier);
    return Column(
      children: [
        ListTile(
          leading: Icon(Icons.schedule, color: p.primaryDark),
          title: const Text(
            'Giờ bắt đầu ngày mới',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            'Theo giờ Việt Nam (GMT+7)',
            style: TextStyle(color: p.inkSoft),
          ),
          trailing: Text(
            _fmt(minutes),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: p.primaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          onTap: () async {
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
              helpText: 'Giờ bắt đầu ngày mới (GMT+7)',
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(alwaysUse24HourFormat: true),
                child: child!,
              ),
            );
            if (t != null) {
              await notifier.setResetMinutes(t.hour * 60 + t.minute);
            }
          },
        ),
        Divider(height: 1, indent: 56, color: p.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Text(
            minutes == 0
                ? 'Đúng 00:00 (GMT+7) là sang ngày mới: việc "1 lần mỗi ngày" '
                      'mở lại, số liệu hôm nay về 0. Giờ luôn tính theo Việt Nam '
                      'dù máy đặt múi giờ khác.'
                : 'Ngày mới bắt đầu lúc ${_fmt(minutes)} (GMT+7). Việc làm trước '
                      '${_fmt(minutes)} được tính cho ngày hôm trước; tuần, tháng, '
                      'năm cũng chuyển kỳ vào giờ này.',
            style: TextStyle(color: p.inkSoft, height: 1.4),
          ),
        ),
        if (minutes != 0)
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => notifier.setResetMinutes(0),
                child: const Text('Đặt lại 00:00'),
              ),
            ),
          ),
      ],
    );
  }
}
