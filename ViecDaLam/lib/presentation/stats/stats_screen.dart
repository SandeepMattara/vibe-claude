import 'package:flutter/material.dart';

/// Giai đoạn 3 sẽ làm màn này.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thống kê')),
      body: const Center(child: Text('Sẽ có ở giai đoạn 3')),
    );
  }
}
