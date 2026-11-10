import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads.dart';
import '../kinh.dart';
import '../models.dart' show normalize;

/// Tất cả kinh + tab Kinh yêu thích (thả tim để lưu).
class KinhScreen extends StatefulWidget {
  const KinhScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<KinhScreen> createState() => _KinhScreenState();
}

class _KinhScreenState extends State<KinhScreen> {
  final _future = loadKinh();
  String _query = '';

  @override
  void initState() {
    super.initState();
    FavoriteKinh.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        bottomNavigationBar: const BannerAdView(),
        appBar: AppBar(
          title: const Text('Kinh nguyện'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Tất cả kinh'),
              Tab(text: 'Kinh yêu thích'),
            ],
          ),
        ),
        body: FutureBuilder<List<Kinh>>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snap.data!;
            return ListenableBuilder(
              listenable: FavoriteKinh.instance,
              builder: (context, _) {
                final q = normalize(_query.trim());
                final shown = [
                  for (final k in all)
                    if (q.isEmpty || k.searchKey.contains(q)) k,
                ];
                final byId = {for (final k in all) k.id: k};
                final favs = [
                  for (final id in FavoriteKinh.instance.ids)
                    if (byId[id] != null) byId[id]!,
                ];
                return TabBarView(
                  children: [
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: SearchBar(
                            hintText: 'Tìm trong ${all.length} kinh…',
                            leading: const Icon(Icons.search),
                            elevation: const WidgetStatePropertyAll(0),
                            onChanged: (v) => setState(() => _query = v),
                          ),
                        ),
                        Expanded(child: _KinhList(items: shown)),
                      ],
                    ),
                    favs.isEmpty
                        ? const _EmptyFav()
                        : _KinhList(items: favs, reorderHint: true),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _KinhList extends StatelessWidget {
  const _KinhList({required this.items, this.reorderHint = false});

  final List<Kinh> items;
  final bool reorderHint;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const Center(child: Text('Không tìm thấy kinh'));
    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
      itemBuilder: (context, i) {
        final k = items[i];
        final fav = FavoriteKinh.instance.contains(k);
        return ListTile(
          title: Text(k.title),
          trailing: IconButton(
            tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
            icon: Icon(
              fav ? Icons.favorite : Icons.favorite_border,
              color: fav ? Colors.red.shade400 : scheme.outline,
            ),
            onPressed: () => FavoriteKinh.instance.toggle(k),
          ),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => KinhReader(kinh: k))),
        );
      },
    );
  }
}

class _EmptyFav extends StatelessWidget {
  const _EmptyFav();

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
            Text('Chưa có kinh yêu thích', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text(
              'Thả tim ♡ ở bài kinh bạn hay đọc để lưu vào đây.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Đọc một bài kinh, chỉnh cỡ chữ (dùng chung cỡ với Lời Chúa).
class KinhReader extends StatefulWidget {
  const KinhReader({super.key, required this.kinh});

  final Kinh kinh;

  @override
  State<KinhReader> createState() => _KinhReaderState();
}

class _KinhReaderState extends State<KinhReader> {
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final s = p.getDouble('lc:scale');
      if (s != null && mounted) setState(() => _scale = s);
    });
  }

  void _zoom(double d) {
    setState(() => _scale = (_scale + d).clamp(0.8, 1.8));
    SharedPreferences.getInstance().then(
      (p) => p.setDouble('lc:scale', _scale),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final k = widget.kinh;
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(
        title: const Text('Kinh'),
        actions: [
          IconButton(
            tooltip: 'Chữ nhỏ',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => _zoom(-0.1),
          ),
          IconButton(
            tooltip: 'Chữ lớn',
            icon: const Icon(Icons.text_increase),
            onPressed: () => _zoom(0.1),
          ),
          ListenableBuilder(
            listenable: FavoriteKinh.instance,
            builder: (context, _) {
              final fav = FavoriteKinh.instance.contains(k);
              return IconButton(
                tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
                icon: Icon(
                  fav ? Icons.favorite : Icons.favorite_border,
                  color: fav ? Colors.red.shade400 : null,
                ),
                onPressed: () => FavoriteKinh.instance.toggle(k),
              );
            },
          ),
        ],
      ),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              k.title,
              style: GoogleFonts.notoSerif(
                fontSize: 22 * _scale,
                fontWeight: FontWeight.bold,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 16),
            HtmlWidget(
              k.html,
              textStyle: GoogleFonts.notoSerif(
                fontSize: 17 * _scale,
                height: 1.6,
                color: dark
                    ? const Color(0xFFEDE7E3)
                    : theme.colorScheme.onSurface,
              ),
              customStylesBuilder: (el) {
                final css = <String, String>{};
                if (el.localName == 'p') css['margin'] = '0 0 12px 0';
                if (el.localName == 'td' || el.localName == 'th') {
                  css['padding'] = '4px 6px';
                  css['vertical-align'] = 'top';
                }
                // Màu tiêu đề xanh lá của web -> màu chủ đạo của app.
                if ((el.attributes['style'] ?? '').contains('color')) {
                  css['color'] = dark ? '#FFB1C4' : '#8B1E3F';
                }
                return css.isEmpty ? null : css;
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Nguồn: conggiao.org',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
