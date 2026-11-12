import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../logic/viet_calendar.dart';

/// Lưới một tháng dương: số lớn là ngày dương, số nhỏ là ngày âm (như web).
///
/// [compact] dùng cho bản xem cả năm: ô thấp hơn và ẩn ngày của tháng kề bên.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.year,
    required this.month,
    required this.selected,
    required this.today,
    required this.minYear,
    required this.maxYear,
    required this.onSelect,
    this.holidayKeys,
    this.eventKeys = const {},
    this.forecastByDay = const {},
    this.compact = false,
  });

  final int year;
  final int month;
  final DateTime? selected;
  final DateTime today;
  final int minYear;
  final int maxYear;
  final ValueChanged<DateTime> onSelect;

  /// Trả tập khoá `tháng*100 + ngày` có lễ của một năm dương.
  final Set<int> Function(int year)? holidayKeys;

  /// Khoá `tháng*100 + ngày` có sự kiện Google Calendar (chấm màu nhấn).
  final Set<int> eventKeys;

  /// Dự báo thời tiết theo ngày: 'YYYY-MM-DD' -> emoji (☀️/🌧️/...).
  final Map<String, String> forecastByDay;
  final bool compact;

  static const weekdayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  static bool _same(DateTime? a, DateTime b) => a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    // Giống web: 42 ô, bắt đầu từ thứ Hai.
    final offset = (DateTime(year, month, 1).weekday + 6) % 7;
    final cells = List.generate(42, (i) => DateTime(year, month, i - offset + 1));
    final rows = <Widget>[
      Row(
        children: [
          for (final w in weekdayLabels)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
                child: Text(
                  w,
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                    size: compact ? 11.5 : 13.5,
                    weight: FontWeight.w700,
                    color: w == 'CN' ? AppColors.tetRed : AppColors.inkSoft,
                  ),
                ),
              ),
            ),
        ],
      ),
    ];
    for (var r = 0; r < 6; r++) {
      final week = cells.sublist(r * 7, r * 7 + 7);
      // Bản thu gọn bỏ hàng không có ngày nào của tháng.
      if (compact && week.every((d) => d.month != month)) continue;
      rows.add(Row(children: [for (final d in week) Expanded(child: _cell(d))]));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  Widget _cell(DateTime d) {
    final inMonth = d.month == month;
    final height = compact ? 40.0 : 60.0;
    if (compact && !inMonth) return SizedBox(height: height);

    final valid = d.year >= minYear && d.year <= maxYear && VietCalendar.inRange(d.year);
    final lunar = valid ? VietCalendar.fromDate(d) : null;
    final isSelected = _same(selected, d);
    final isToday = _same(today, d);
    final holiday = valid && (holidayKeys?.call(d.year).contains(d.month * 100 + d.day) ?? false);
    final hasEvent = inMonth && eventKeys.contains(d.month * 100 + d.day);
    final dayKey = '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
    final weatherEmoji = (!compact && inMonth) ? forecastByDay[dayKey] : null;

    final Color? bg = isSelected ? AppColors.primary : (isToday ? AppColors.bgAlt : null);
    final Color dayColor = isSelected
        ? AppColors.onPrimary
        : holiday
            ? AppColors.tetRed
            : inMonth
                ? AppColors.ink
                : AppColors.inkMuted;
    final Color lunarColor = isSelected
        ? AppColors.onPrimary
        : (holiday || lunar?.day == 1)
            ? AppColors.tetRed
            : AppColors.inkMuted;
    final lunarText = lunar == null
        ? '—'
        : lunar.day == 1
            ? '1/${lunar.month}${lunar.leap ? 'n' : ''}'
            : '${lunar.day}';

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: valid,
      label: lunar == null
          ? 'Ngoài khoảng tra cứu'
          : 'Ngày ${d.day}/${d.month}, âm lịch ${lunar.day}/${lunar.month}${lunar.leap ? ' nhuận' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Opacity(
          opacity: valid ? 1 : .3,
          child: Material(
            color: bg ?? Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(compact ? 8 : 12),
              side: isToday && !isSelected ? BorderSide(color: AppColors.lineStrong) : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: valid ? () => onSelect(d) : null,
              child: SizedBox(
                height: height,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${d.day}',
                      style: AppText.sans(size: compact ? 13.5 : 16, weight: FontWeight.w700, color: dayColor, height: 1.15),
                    ),
                    SizedBox(height: compact ? 1 : 3),
                    Text(
                      lunarText,
                      maxLines: 1,
                      style: AppText.sans(size: compact ? 9.5 : 11.5, weight: FontWeight.w600, color: lunarColor, height: 1.1),
                    ),
                    if (!compact)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (weatherEmoji != null)
                            Text(weatherEmoji, style: const TextStyle(fontSize: 12, height: 1.1))
                          else
                            _dot(holiday ? (isSelected ? AppColors.onPrimary : AppColors.tetRed) : Colors.transparent),
                          if (hasEvent) ...[
                            const SizedBox(width: 3),
                            _dot(isSelected ? AppColors.onPrimary : AppColors.primaryDeep),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _dot(Color c) => Container(
        margin: const EdgeInsets.only(top: 3),
        width: 5,
        height: 5,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c),
      );
}
