import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../ads.dart';

/// Tên icon trong JSON nội dung -> IconData (danh sách cố định khi soạn nội dung).
const _icons = <String, IconData>{
  'public': Icons.public,
  'wb_sunny': Icons.wb_sunny,
  'park': Icons.park,
  'water': Icons.water,
  'sailing': Icons.sailing,
  'waves': Icons.waves,
  'local_fire_department': Icons.local_fire_department,
  'landscape': Icons.landscape,
  'terrain': Icons.terrain,
  'star': Icons.star,
  'child_care': Icons.child_care,
  'family_restroom': Icons.family_restroom,
  'pets': Icons.pets,
  'gavel': Icons.gavel,
  'shield': Icons.shield,
  'sports_martial_arts': Icons.sports_martial_arts,
  'castle': Icons.castle,
  'account_balance': Icons.account_balance,
  'menu_book': Icons.menu_book,
  'lightbulb': Icons.lightbulb,
  'restaurant': Icons.restaurant,
  'wine_bar': Icons.wine_bar,
  'set_meal': Icons.set_meal,
  'healing': Icons.healing,
  'visibility': Icons.visibility,
  'accessibility_new': Icons.accessibility_new,
  'volunteer_activism': Icons.volunteer_activism,
  'favorite': Icons.favorite,
  'church': Icons.church,
  'cloud': Icons.cloud,
  'flare': Icons.flare,
  'bedtime': Icons.bedtime,
  'groups': Icons.groups,
  'person': Icons.person,
  'directions_walk': Icons.directions_walk,
  'emoji_nature': Icons.emoji_nature,
  'grass': Icons.grass,
  'spa': Icons.spa,
  'local_florist': Icons.local_florist,
  'music_note': Icons.music_note,
  'campaign': Icons.campaign,
  'key': Icons.key,
  'lock_open': Icons.lock_open,
  'door_front': Icons.door_front_door,
  'egg': Icons.egg,
  'bakery_dining': Icons.bakery_dining,
  'auto_awesome': Icons.auto_awesome,
  'location_city': Icons.location_city,
  'temple_buddhist': Icons.temple_buddhist,
  'flag': Icons.flag,
  'route': Icons.route,
  'history_edu': Icons.history_edu,
};

IconData iconByName(String? n) => _icons[n] ?? Icons.menu_book;

Future<List<Map<String, dynamic>>> _loadList(String asset) async =>
    List<Map<String, dynamic>>.from(
      jsonDecode(await rootBundle.loadString(asset)),
    );

/// Ô icon tròn màu theme (thay cho ảnh minh hoạ).
class StoryIcon extends StatelessWidget {
  const StoryIcon(
    this.name, {
    super.key,
    this.size = 48,
    this.oldTestament = true,
  });

  final String? name;
  final double size;
  final bool oldTestament;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: oldTestament
              ? const [Color(0xFF8B1E3F), Color(0xFFB0458F)]
              : [scheme.tertiary, scheme.primary],
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(iconByName(name), color: Colors.white, size: size * 0.52),
    );
  }
}

TextStyle _body(BuildContext context) {
  final theme = Theme.of(context);
  return GoogleFonts.notoSerif(
    fontSize: 17,
    height: 1.65,
    color: theme.brightness == Brightness.dark
        ? const Color(0xFFEDE7E3)
        : theme.colorScheme.onSurface,
  );
}

// ---------------------------------------------------------------------------
// Câu chuyện Kinh Thánh

class TruyenKinhThanhScreen extends StatelessWidget {
  const TruyenKinhThanhScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _loadList('assets/truyen_kinh_thanh.json'),
      builder: (context, snap) {
        final all = snap.data ?? const [];
        final cu = [
          for (final s in all)
            if (s['giao_uoc'] == 'cuu_uoc') s,
        ];
        final tan = [
          for (final s in all)
            if (s['giao_uoc'] != 'cuu_uoc') s,
        ];
        return DefaultTabController(
          length: 2,
          child: Scaffold(
            bottomNavigationBar: const BannerAdView(),
            appBar: AppBar(
              title: Text(
                '${all.isEmpty ? '' : '${all.length} '}Câu chuyện Kinh Thánh',
              ),
              bottom: TabBar(
                tabs: [
                  Tab(text: 'Cựu Ước (${cu.length})'),
                  Tab(text: 'Tân Ước (${tan.length})'),
                ],
              ),
            ),
            body: !snap.hasData
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    children: [
                      _StoryList(items: cu, all: all),
                      _StoryList(items: tan, all: all),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _StoryList extends StatelessWidget {
  const _StoryList({required this.items, required this.all});

  final List<Map<String, dynamic>> items, all;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: items.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 80),
      itemBuilder: (context, i) {
        final s = items[i];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: StoryIcon(
            s['icon'],
            oldTestament: s['giao_uoc'] == 'cuu_uoc',
          ),
          title: Text(
            '${s['stt']}. ${s['ten']}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(s['tham_chieu'] ?? ''),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => _StoryPage(all: all, index: all.indexOf(s)),
            ),
          ),
        );
      },
    );
  }
}

/// Đọc từng câu chuyện, vuốt ngang để sang câu chuyện kế.
class _StoryPage extends StatefulWidget {
  const _StoryPage({required this.all, required this.index});

  final List<Map<String, dynamic>> all;
  final int index;

  @override
  State<_StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<_StoryPage> {
  late final _ctrl = PageController(initialPage: widget.index);
  late int _i = widget.index;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(title: Text('${_i + 1} / ${widget.all.length}')),
      body: PageView.builder(
        controller: _ctrl,
        itemCount: widget.all.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (context, i) {
          final s = widget.all[i];
          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                Row(
                  children: [
                    StoryIcon(
                      s['icon'],
                      size: 64,
                      oldTestament: s['giao_uoc'] == 'cuu_uoc',
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['ten'],
                            style: GoogleFonts.notoSerif(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${s['giao_uoc'] == 'cuu_uoc' ? 'Cựu Ước' : 'Tân Ước'} · ${s['tham_chieu']}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(s['tom_tat'] ?? '', style: _body(context)),
                const SizedBox(height: 24),
                Text(
                  'Vuốt sang trái/phải để đọc câu chuyện khác',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tóm lược lịch sử Cựu Ước: dòng thời gian các thời kỳ.

class CuuUocScreen extends StatelessWidget {
  const CuuUocScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(title: const Text('Lịch sử Cựu Ước')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadList('assets/cuu_uoc_lich_su.json'),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data!;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 16, 32),
            itemCount: items.length,
            itemBuilder: (context, i) {
              final p = items[i];
              final last = i == items.length - 1;
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Trục thời gian
                    SizedBox(
                      width: 56,
                      child: Column(
                        children: [
                          StoryIcon(p['icon'], size: 44),
                          if (!last)
                            Expanded(
                              child: Container(
                                width: 3,
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                color: scheme.primary.withValues(alpha: 0.35),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _PeriodPage(p: p),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p['thoi_gian'] ?? '',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(color: scheme.primary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p['stt']}. ${p['ten']}',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    p['y_nghia'] ?? '',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PeriodPage extends StatelessWidget {
  const _PeriodPage({required this.p});

  final Map<String, dynamic> p;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final people = List<String>.from(p['nhan_vat'] ?? const []);
    final books = List<String>.from(p['sach'] ?? const []);
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(title: Text('Thời kỳ ${p['stt']}')),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                StoryIcon(p['icon'], size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p['ten'],
                        style: GoogleFonts.notoSerif(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p['thoi_gian'] ?? '',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (people.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Nhân vật chính', style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final n in people) Chip(label: Text(n))],
              ),
            ],
            if (books.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Sách Kinh Thánh', style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final b in books)
                    Chip(
                      avatar: const Icon(Icons.menu_book, size: 16),
                      label: Text(b),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Text(p['tom_tat'] ?? '', style: _body(context)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(
                  alpha: 0.5,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(p['y_nghia'] ?? '')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
