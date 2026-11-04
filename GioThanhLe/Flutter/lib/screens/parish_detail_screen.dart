import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads.dart';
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
                    background: CachedNetworkImage(
                      imageUrl: parish.image!,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) =>
                          Container(color: theme.colorScheme.primaryContainer),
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
