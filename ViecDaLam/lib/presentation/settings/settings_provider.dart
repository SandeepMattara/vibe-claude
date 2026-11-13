import 'dart:developer' as dev;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day_calendar.dart';
import '../../data/db/database.dart';
import '../providers.dart';
import '../theme/app_palette.dart';

class AppSettings {
  const AppSettings({
    this.theme = AppThemeChoice.system,
    this.resetMinutes = 0,
  });

  final AppThemeChoice theme;

  /// Giờ bắt đầu ngày mới, tính bằng phút sau 00:00 GMT+7.
  final int resetMinutes;

  AppSettings copyWith({AppThemeChoice? theme, int? resetMinutes}) =>
      AppSettings(
        theme: theme ?? this.theme,
        resetMinutes: resetMinutes ?? this.resetMinutes,
      );

  static const themeKey = 'app.theme';
  static const resetKey = 'day.resetMinutes';

  /// Đọc trước runApp để màn đầu tiên đã đúng màu, không bị nháy.
  static Future<AppSettings> load(AppDatabase db) async {
    try {
      final rows = await db.select(db.settings).get();
      final map = {for (final r in rows) r.key: r.value};
      final reset = int.tryParse(map[resetKey] ?? '') ?? 0;
      return AppSettings(
        theme: AppThemeChoice.fromName(map[themeKey]),
        resetMinutes: reset.clamp(0, 24 * 60 - 1),
      );
    } catch (e) {
      dev.log('Không đọc được cài đặt', error: e, name: 'settings');
      return const AppSettings();
    }
  }
}

/// Giá trị nạp sẵn ở main(), override trong ProviderScope.
final initialSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  Future<void> setTheme(AppThemeChoice choice) async {
    state = state.copyWith(theme: choice);
    await ref
        .read(taskRepositoryProvider)
        .setSetting(AppSettings.themeKey, choice.name);
    await _syncWidget(); // widget đổi màu theo theme của app
  }

  /// Đổi giờ reset làm thay đổi "hôm nay", tháng hiện tại... nên đồng bộ widget.
  Future<void> setResetMinutes(int minutes) async {
    state = state.copyWith(resetMinutes: minutes);
    await ref
        .read(taskRepositoryProvider)
        .setSetting(AppSettings.resetKey, '$minutes');
    await _syncWidget();
  }

  Future<void> _syncWidget() async {
    try {
      await ref.read(widgetSyncProvider).sync();
    } catch (e) {
      dev.log('Widget sync lỗi', error: e, name: 'sync');
    }
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Lịch ngày logic (GMT+7 + giờ reset) dùng chung toàn app.
final calendarProvider = Provider<DayCalendar>(
  (ref) => DayCalendar(
    reset: Duration(
      minutes: ref.watch(settingsProvider.select((s) => s.resetMinutes)),
    ),
  ),
);
