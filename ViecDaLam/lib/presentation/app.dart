import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_config.dart';
import 'home_shell.dart';
import 'settings/settings_provider.dart';
import 'theme/app_palette.dart';
import 'theme/app_theme.dart';

class ViecApp extends ConsumerWidget {
  const ViecApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(settingsProvider.select((s) => s.theme));
    // "Theo hệ thống": sáng = vàng, tối = xanh đen; màu khác thì cố định.
    final isSystem = choice == AppThemeChoice.system;
    final light = buildAppTheme(choice.palette(platformDark: false));
    final dark = buildAppTheme(choice.palette(platformDark: true));
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: isSystem ? ThemeMode.system : ThemeMode.light,
      locale: const Locale('vi', 'VN'),
      supportedLocales: const [Locale('vi', 'VN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomeShell(),
    );
  }
}
