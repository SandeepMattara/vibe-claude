import 'package:flutter/material.dart';

import '../../core/calendar/source_calendar_view.dart';
import '../../core/calendar/sources/catholic_source.dart';
import 'catholic_header.dart';

class CatholicScreen extends StatelessWidget {
  const CatholicScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch Công Giáo')),
      body: const SourceCalendarView(
        source: CatholicSource(),
        headerExtension: CatholicHeader(),
      ),
    );
  }
}
