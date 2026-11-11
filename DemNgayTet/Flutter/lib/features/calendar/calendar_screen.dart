import 'package:flutter/material.dart';

import 'widgets/calendar_view.dart';

/// Màn "Lịch âm" (web: /lich-am). Cũng là gốc của một tab dưới đáy nên tự có
/// Scaffold/AppBar riêng; nút quay lại chỉ hiện khi được đẩy vào như trang con.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch âm')),
      body: const CalendarView(),
    );
  }
}
