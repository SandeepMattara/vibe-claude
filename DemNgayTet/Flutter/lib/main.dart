import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'app/app_shell.dart';
import 'app/routes.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/widget_bridge/calendar_widget_bridge.dart';
import 'features/calendar/data/calendar_filter.dart';
import 'features/calendar/data/task_store.dart';
import 'features/widget_promo/widget_promo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones(); // cần cho device_calendar TZDateTime
  await Future.wait([
    ThemeController.load(),
    CalendarFilter.instance.load(),
    TaskStore.instance.load(),
    WidgetPromo.instance.load(),
  ]);
  runApp(const DemNgayTetApp());
  // Ghi sự kiện lịch gia đình / công giáo / phật giáo ra cho widget (sau khung hình đầu,
  // không chặn lúc mở app); lưu/xoá công việc thì đồng bộ lại.
  WidgetsBinding.instance.addPostFrameCallback((_) => CalendarWidgetBridge.sync().ignore());
  TaskStore.instance.addListener(CalendarWidgetBridge.schedule);
}

class DemNgayTetApp extends StatefulWidget {
  const DemNgayTetApp({super.key});

  @override
  State<DemNgayTetApp> createState() => _DemNgayTetAppState();
}

class _DemNgayTetAppState extends State<DemNgayTetApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeController.choice.addListener(_onChanged);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    ThemeController.choice.removeListener(_onChanged);
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    super.dispose();
  }

  /// Màn hình không tự tắt khi app đang mở — người dùng hay để điện thoại
  /// trên bàn ngắm lịch / đếm ngược.
  ///
  /// Nhả ra khi app chạy nền: trên iOS cờ `idleTimerDisabled` là của cả tiến
  /// trình và không tự hết khi thoát app, giữ nguyên sẽ ghim màn hình sáng cả
  /// lúc user đã sang app khác. (Android thì cờ gắn theo cửa sổ nên tự nhả,
  /// nhưng vẫn gọi cho hai nền tảng giống nhau.)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      WakelockPlus.enable();
      CalendarWidgetBridge.schedule();
    } else {
      WakelockPlus.disable();
    }
  }

  // Chế độ "Theo hệ thống": đổi theo iOS/Android khi người dùng bật/tắt dark mode.
  @override
  void didChangePlatformBrightness() => _onChanged();

  void _onChanged() => setState(() {});

  AppPalette get _palette => ThemeController.choice.value.palette(
        platformDark: WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
      );

  @override
  Widget build(BuildContext context) {
    final palette = _palette;
    final dark = palette.brightness == Brightness.dark;
    AppColors.current = palette;
    SystemChrome.setSystemUIOverlayStyle(dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
    // Màu lấy trực tiếp từ AppColors (không qua Theme.of), nên đổi theme phải dựng
    // lại toàn bộ cây: KeyedSubtree theo bảng màu làm việc đó.
    return KeyedSubtree(
      key: ValueKey(palette),
      child: MaterialApp(
        title: 'Sắp Tết',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.current,
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const AppShell(),
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
