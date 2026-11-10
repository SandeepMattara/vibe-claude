import 'package:flutter/material.dart';

import '../custom_churches.dart';
import '../models.dart';
import '../my_churches.dart';
import 'add_church_screen.dart';
import 'parish_detail_screen.dart';
import 'parish_list_screen.dart' show ParishThumb;

/// Nhà thờ yêu thích (kèm trạng thái nhắc lễ) và nhà thờ người dùng tự thêm.
class MyChurchesScreen extends StatelessWidget {
  const MyChurchesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nhà thờ của tôi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AddChurchScreen())),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Thêm nhà thờ'),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          MyChurches.instance,
          CustomChurches.instance,
        ]),
        builder: (context, _) => FutureBuilder(
          future: Future.wait([
            MyChurches.instance.resolve(),
            CustomChurches.instance.load(),
          ]),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final favs = snap.data![0] as List<(Parish, List<Parish>)>;
            final custom = snap.data![1] as List<Parish>;
            if (favs.isEmpty && custom.isEmpty) return const _Empty();
            final theme = Theme.of(context);
            return ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (favs.isNotEmpty) ...[
                  _Header('Yêu thích', theme),
                  for (final (p, all) in favs) _Tile(parish: p, all: all),
                ],
                if (custom.isNotEmpty) ...[
                  _Header('Nhà thờ bạn đã thêm', theme),
                  for (final p in custom) _Tile(parish: p, all: custom),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text, this.theme);

  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(
      text,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.parish, required this.all});

  final Parish parish;
  final List<Parish> all;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reminder = MyChurches.instance.reminderOf(parish);
    final next = parish.nextMassToday(DateTime.now());
    return ListTile(
      leading: ParishThumb(url: parish.image, size: 52),
      title: Text(
        parish.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        [
          if (!parish.hasSchedule)
            'Chưa có lịch lễ'
          else
            next == null ? 'Hôm nay đã hết lễ' : 'Lễ kế tiếp: $next',
          if (reminder > 0) 'Nhắc trước $reminder phút',
        ].join(' · '),
      ),
      trailing: reminder > 0
          ? Icon(Icons.notifications_active, color: scheme.primary)
          : const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ParishDetailScreen(parish: parish, all: all),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_border,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text('Chưa có nhà thờ nào', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text(
              'Bấm ♡ ở trang nhà thờ để lưu vào đây và bật nhắc giờ lễ, '
              'hoặc thêm nhà thờ chưa có trong danh sách.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
