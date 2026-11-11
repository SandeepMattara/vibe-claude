import 'package:flutter/material.dart';

import 'logic/viet_calendar.dart';
import 'widgets/calendar_view.dart';

/// Màn "Lịch vạn niên NĂM" (web: /lich-van-nien-2026, /lich-van-nien-2027).
/// Web chỉ có hai năm; app nhận năm bất kỳ trong khoảng thuật toán hỗ trợ.
class VanNienScreen extends StatelessWidget {
  const VanNienScreen({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context) {
    // Ngoài 1900–2100 thuật toán không tính được → đưa về biên gần nhất.
    final y = year.clamp(VietCalendar.minYear, VietCalendar.maxYear);
    return Scaffold(
      appBar: AppBar(
        title: Text('Lịch vạn niên $y'),
        actions: [
          IconButton(
            tooltip: 'Năm trước',
            onPressed: y > VietCalendar.minYear ? () => _go(context, y - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Năm sau',
            onPressed: y < VietCalendar.maxYear ? () => _go(context, y + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      body: CalendarView(key: ValueKey(y), year: y),
    );
  }

  // Thay trang tại chỗ để nút quay lại không phải lùi qua từng năm.
  void _go(BuildContext context, int y) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => VanNienScreen(year: y),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }
}
