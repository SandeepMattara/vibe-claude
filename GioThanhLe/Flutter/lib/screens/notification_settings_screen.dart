import 'package:flutter/material.dart';

import '../my_churches.dart';
import '../notifications.dart';
import 'my_churches_screen.dart';

/// Bật/tắt Lời Chúa mỗi sáng và xem các nhà thờ đang được nhắc giờ lễ.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool? _on;
  TimeOfDay _time = const TimeOfDay(hour: 6, minute: 0);

  @override
  void initState() {
    super.initState();
    Notifications.dailySetting().then((v) {
      if (mounted) {
        setState(() {
          _on = v.$1;
          _time = v.$2;
        });
      }
    });
  }

  Future<void> _set(bool on, TimeOfDay t) async {
    if (on && !await Notifications.requestPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hãy bật quyền Thông báo cho app trong Cài đặt'),
          ),
        );
      }
      return;
    }
    setState(() {
      _on = on;
      _time = t;
    });
    await Notifications.setDaily(on, t);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) await _set(true, t);
  }

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Thông báo')),
      body: _on == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.wb_sunny_outlined),
                  title: const Text('Lời Chúa mỗi sáng'),
                  subtitle: const Text(
                    'Câu Lời Chúa trong ngày, bấm để đọc cả bài',
                  ),
                  value: _on!,
                  onChanged: (v) => _set(v, _time),
                ),
                ListTile(
                  enabled: _on!,
                  leading: const Icon(Icons.schedule),
                  title: const Text('Giờ nhận'),
                  trailing: Text(
                    _fmt(_time),
                    style: theme.textTheme.titleMedium,
                  ),
                  onTap: _pickTime,
                ),
                const Divider(),
                ListenableBuilder(
                  listenable: MyChurches.instance,
                  builder: (context, _) {
                    final n = MyChurches.instance.reminders.length;
                    return ListTile(
                      leading: const Icon(Icons.notifications_active_outlined),
                      title: const Text('Nhắc giờ lễ'),
                      subtitle: Text(
                        n == 0
                            ? 'Chưa bật. Mở trang nhà thờ › Nhắc giờ lễ để bật'
                            : 'Đang nhắc ở $n nhà thờ',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MyChurchesScreen(),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }
}
