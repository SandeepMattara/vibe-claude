import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads.dart';
import '../custom_churches.dart';
import '../my_churches.dart';
import '../notifications.dart';
import 'add_church_screen.dart';
import '../models.dart';
import 'parish_list_screen.dart';

class ParishDetailScreen extends StatelessWidget {
  const ParishDetailScreen({
    super.key,
    required this.parish,
    required this.all,
  });

  final Parish parish;
  final List<Parish> all;

  Future<void> _open(BuildContext context, Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Không mở được liên kết')));
    }
  }

  Uri _mapsUri() => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    // Bỏ phần địa chỉ cũ trong ngoặc để Maps tìm chính xác hơn.
    'query': parish.exactCoords
        ? '${parish.lat},${parish.lng}'
        : 'Nhà thờ ${parish.name}, '
              '${parish.address.replaceAll(RegExp(r'\s*\(.*\)\s*$'), '')}',
  });

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xoá nhà thờ này?'),
        content: Text(parish.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (MyChurches.instance.isFavorite(parish)) {
      await MyChurches.instance.toggleFavorite(parish);
    }
    await CustomChurches.instance.delete(parish);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final siblings = all
        .where(
          (p) =>
              parish.deanery.isNotEmpty &&
              p.deanery == parish.deanery &&
              p != parish,
        )
        .toList();

    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 180,
            // Nền tím khi thu gọn để chữ/icon trắng luôn đọc được.
            backgroundColor: parish.image == null
                ? const Color(0xFF8B1E3F)
                : null,
            foregroundColor: parish.image == null ? Colors.white : null,
            actions: [
              ListenableBuilder(
                listenable: MyChurches.instance,
                builder: (context, _) {
                  final fav = MyChurches.instance.isFavorite(parish);
                  return IconButton(
                    tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
                    icon: Icon(fav ? Icons.favorite : Icons.favorite_border),
                    onPressed: () => MyChurches.instance.toggleFavorite(parish),
                  );
                },
              ),
              if (CustomChurches.isCustom(parish))
                PopupMenuButton<String>(
                  onSelected: (v) => v == 'edit'
                      ? Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => AddChurchScreen(editing: parish),
                          ),
                        )
                      : _confirmDelete(context),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Sửa')),
                    PopupMenuItem(value: 'delete', child: Text('Xoá')),
                  ],
                )
              else
                IconButton(
                  tooltip: 'Mở trên web',
                  icon: const Icon(Icons.open_in_browser),
                  onPressed: () => _open(context, Uri.parse(parish.url)),
                ),
            ],
            flexibleSpace: parish.image == null
                // Không có ảnh: nền gradient theo màu theme, tên nằm trong.
                ? FlexibleSpaceBar(
                    centerTitle: false,
                    titlePadding: const EdgeInsetsDirectional.only(
                      start: 52,
                      bottom: 16,
                      end: 56,
                    ),
                    title: Text(
                      parish.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white),
                    ),
                    background: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF8B1E3F), Color(0xFFB0458F)],
                        ),
                      ),
                    ),
                  )
                // Có ảnh: chỉ ảnh, tên đặt bên dưới.
                : FlexibleSpaceBar(
                    background: ParishImage(
                      url: parish.image!,
                      fallback: Container(
                        color: theme.colorScheme.primaryContainer,
                      ),
                    ),
                  ),
          ),
          SliverList.list(
            children: [
              if (parish.image != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(
                    parish.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              _Section(
                title: 'Thông tin',
                child: Column(
                  children: [
                    if (parish.deanery.isNotEmpty)
                      _InfoRow(
                        Icons.account_balance_outlined,
                        'Giáo hạt',
                        parish.deanery,
                      ),
                    _InfoRow(
                      Icons.place_outlined,
                      'Địa chỉ',
                      parish.address,
                      action: 'Chỉ đường',
                      onTap: () => _open(context, _mapsUri()),
                    ),
                    if (parish.patron.isNotEmpty)
                      _InfoRow(Icons.star_outline, 'Bổn mạng', parish.patron),
                    if (parish.phone.isNotEmpty)
                      _InfoRow(
                        Icons.phone_outlined,
                        'Điện thoại',
                        parish.phone,
                        action: 'Gọi',
                        onTap: () => _open(
                          context,
                          Uri(scheme: 'tel', path: _digits(parish.phone)),
                        ),
                      ),
                    if (parish.founded.isNotEmpty)
                      _InfoRow(
                        Icons.event_outlined,
                        'Năm thành lập',
                        parish.founded,
                      ),
                  ],
                ),
              ),
              _Section(
                title: 'Giờ lễ',
                child: _MassTable(parish: parish),
              ),
              if (parish.hasSchedule)
                _Section(
                  title: 'Nhắc giờ lễ',
                  child: _ReminderPicker(parish: parish),
                ),
              if (parish.priests.isNotEmpty)
                _Section(
                  title: 'Linh mục',
                  child: Column(
                    children: [
                      for (final p in parish.priests)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 26,
                            backgroundImage: p.image == null
                                ? null
                                : CachedNetworkImageProvider(p.image!),
                            child: p.image == null
                                ? const Icon(Icons.person)
                                : null,
                          ),
                          title: Text(p.name),
                          subtitle: Text(
                            [
                              p.role,
                              if (p.since.isNotEmpty) 'từ ${p.since}',
                            ].join(' · '),
                          ),
                          trailing: p.phone.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.phone),
                                  onPressed: () => _open(
                                    context,
                                    Uri(scheme: 'tel', path: _digits(p.phone)),
                                  ),
                                ),
                        ),
                    ],
                  ),
                ),
              if (parish.posts.isNotEmpty)
                _Section(
                  title: 'Bài viết liên quan',
                  child: Column(
                    children: [
                      for (final post in parish.posts.take(8))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: const Icon(Icons.article_outlined),
                          title: Text(post.title),
                          onTap: () => _open(context, Uri.parse(post.url)),
                        ),
                    ],
                  ),
                ),
              if (siblings.isNotEmpty)
                _Section(
                  title: 'Giáo xứ cùng giáo hạt',
                  child: SizedBox(
                    height: 150,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: siblings.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final s = siblings[i];
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ParishDetailScreen(parish: s, all: all),
                            ),
                          ),
                          child: SizedBox(
                            width: 110,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ParishThumb(url: s.image, size: 110),
                                const SizedBox(height: 4),
                                Text(
                                  s.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 32),
            ],
          ),
        ],
      ),
    );
  }

  /// Lấy số đầu tiên khi ô điện thoại chứa nhiều số ("A - B", "A / B", "A, B").
  static String _digits(String s) => s
      .split(RegExp(r'\s[-/]\s|[,;]'))
      .first
      .replaceAll(RegExp(r'[^0-9+]'), '');
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value, {this.action, this.onTap});

  final IconData icon;
  final String label, value;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                Text(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          if (action != null)
            TextButton(onPressed: onTap, child: Text(action!)),
        ],
      ),
    );
  }
}

class _MassTable extends StatelessWidget {
  const _MassTable({required this.parish});

  final Parish parish;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = dayIndexOf(DateTime.now());
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < 7; i++)
            Container(
              color: i == today ? scheme.primaryContainer : null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      dayLabels[i],
                      style: TextStyle(
                        fontWeight: i == today ? FontWeight.bold : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: parish.massTimes[i].isEmpty
                          ? [const Text('—')]
                          : [
                              for (final t in parish.massTimes[i])
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: scheme.outline),
                                  ),
                                  child: Text(t),
                                ),
                            ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Chọn nhắc trước giờ lễ bao lâu (lặp hằng tuần theo lịch lễ của nhà thờ).
class _ReminderPicker extends StatelessWidget {
  const _ReminderPicker({required this.parish});

  final Parish parish;

  Future<void> _set(BuildContext context, int minutes) async {
    if (minutes > 0 && !await Notifications.requestPermission()) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hãy bật quyền Thông báo cho app trong Cài đặt'),
          ),
        );
      }
      return;
    }
    await MyChurches.instance.setReminder(parish, minutes);
    if (context.mounted && minutes > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sẽ nhắc trước $minutes phút mỗi giờ lễ. '
            'Đã thêm vào "Nhà thờ của tôi".',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MyChurches.instance,
      builder: (context, _) {
        final cur = MyChurches.instance.reminderOf(parish);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in MyChurches.reminderOptions)
                  ChoiceChip(
                    label: Text(m == 0 ? 'Tắt' : 'Trước $m phút'),
                    selected: cur == m,
                    onSelected: (_) => _set(context, m),
                  ),
              ],
            ),
            if (cur > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Thông báo trước mỗi giờ lễ trong tuần, kể cả khi không mở app.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        );
      },
    );
  }
}
