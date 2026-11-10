import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ads.dart';

/// Phân biệt Kitô giáo – Công giáo – Chính Thống – Tin Lành – Anh giáo:
/// tab Sơ đồ (cây + điểm chung), tab So sánh (bảng), tab Thuật ngữ.
class PhanBietScreen extends StatelessWidget {
  const PhanBietScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        bottomNavigationBar: const BannerAdView(),
        appBar: AppBar(
          title: const Text('Phân biệt các Giáo hội'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Sơ đồ'),
              Tab(text: 'So sánh'),
              Tab(text: 'Thuật ngữ'),
            ],
          ),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: rootBundle
              .loadString('assets/phan_biet_kito_giao.json')
              .then((s) => jsonDecode(s) as Map<String, dynamic>),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snap.data!;
            return TabBarView(
              children: [_TreeTab(d), _TableTab(d), _TermsTab(d)],
            );
          },
        ),
      ),
    );
  }
}

const _branchColors = [
  Color(0xFF8B1E3F), // Công giáo
  Color(0xFF1E5AA8), // Chính Thống
  Color(0xFF2E7D32), // Tin Lành
  Color(0xFF6A3FA0), // Anh giáo
  Color(0xFFB26A00),
];

Color _colorFor(int i) => _branchColors[i % _branchColors.length];

// ---- Tab 1: sơ đồ cây ------------------------------------------------------

class _TreeTab extends StatelessWidget {
  const _TreeTab(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tree = d['cay'] as Map<String, dynamic>;
    final root = tree['goc'] as Map<String, dynamic>;
    final branches = List<Map<String, dynamic>>.from(tree['nhanh'] ?? const []);
    final rootName = root['ten'] as String;
    // Nhánh cấp 1 = tách từ gốc; nhánh con nằm dưới nhánh cha.
    final top = [
      for (final b in branches)
        if (b['tach_tu'] == rootName ||
            b['tach_tu'] == 'goc' ||
            b['tach_tu'] == null)
          b,
    ];
    List<Map<String, dynamic>> childrenOf(String name) => [
      for (final b in branches)
        if (b['tach_tu'] == name) b,
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(d['gioi_thieu'] ?? '', style: theme.textTheme.bodyMedium),
        const SizedBox(height: 16),
        _Node(
          title: rootName,
          year: root['nam'],
          desc: root['mo_ta'],
          color: theme.colorScheme.onSurface,
          big: true,
        ),
        for (var i = 0; i < top.length; i++)
          _Branch(
            node: top[i],
            color: _colorFor(i),
            last: i == top.length - 1,
            children: childrenOf(top[i]['ten']),
          ),
        const SizedBox(height: 20),
        _BulletCard(
          title: 'Điểm chung của mọi Kitô hữu',
          icon: Icons.handshake_outlined,
          items: List<String>.from(d['diem_chung'] ?? const []),
        ),
        const SizedBox(height: 12),
        _BulletCard(
          title: 'Ghi nhớ nhanh',
          icon: Icons.lightbulb_outline,
          items: List<String>.from(d['ghi_nho'] ?? const []),
        ),
      ],
    );
  }
}

/// Một nhánh: đường nối từ trục chính + thẻ nhánh + các nhánh con thụt vào.
class _Branch extends StatelessWidget {
  const _Branch({
    required this.node,
    required this.color,
    required this.last,
    required this.children,
  });

  final Map<String, dynamic> node;
  final Color color;
  final bool last;
  final List<Map<String, dynamic>> children;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outlineVariant;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // trục dọc + nhánh ngang
          SizedBox(
            width: 28,
            child: Stack(
              children: [
                Positioned(
                  left: 12,
                  top: 0,
                  bottom: last ? null : 0,
                  height: last ? 34 : null,
                  child: Container(width: 3, color: line),
                ),
                Positioned(
                  left: 12,
                  top: 32,
                  child: Container(width: 16, height: 3, color: line),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Node(
                    title: node['ten'],
                    year: node['nam'],
                    event: node['su_kien'],
                    desc: node['mo_ta'],
                    color: color,
                  ),
                  if (children.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in children)
                            Tooltip(
                              message: [
                                c['nam'],
                                c['mo_ta'],
                              ].whereType<String>().join(' · '),
                              triggerMode: TooltipTriggerMode.tap,
                              child: Chip(
                                visualDensity: VisualDensity.compact,
                                side: BorderSide(
                                  color: color.withValues(alpha: 0.5),
                                ),
                                label: Text(
                                  c['nam'] == null
                                      ? c['ten']
                                      : '${c['ten']} · ${c['nam']}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({
    required this.title,
    required this.color,
    this.year,
    this.event,
    this.desc,
    this.big = false,
  });

  final String title;
  final Color color;
  final String? year, event, desc;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: big ? 0.08 : 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style:
                      (big
                              ? theme.textTheme.titleLarge
                              : theme.textTheme.titleMedium)
                          ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (year != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    year!,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
            ],
          ),
          if (event != null) ...[
            const SizedBox(height: 4),
            Text(
              event!,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (desc != null) ...[
            const SizedBox(height: 4),
            Text(desc!, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _BulletCard extends StatelessWidget {
  const _BulletCard({
    required this.title,
    required this.icon,
    required this.items,
  });

  final String title;
  final IconData icon;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (items.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 8),
            for (final s in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(s)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---- Tab 2: bảng so sánh ---------------------------------------------------

class _TableTab extends StatelessWidget {
  const _TableTab(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = d['bang_so_sanh'] as Map<String, dynamic>;
    final cols = List<String>.from(t['cot']);
    final rows = List<Map<String, dynamic>>.from(t['dong']);
    // Mỗi tiêu chí là một thẻ: 4 Giáo hội xếp dọc, dễ đọc trên điện thoại hơn bảng rộng.
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: rows.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (var c = 0; c < cols.length; c++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(radius: 6, backgroundColor: _colorFor(c)),
                    const SizedBox(width: 4),
                    Text(cols[c], style: theme.textTheme.labelMedium),
                  ],
                ),
            ],
          );
        }
        final r = rows[i - 1];
        final vals = List<String>.from(r['gia_tri']);
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r['tieu_chi'],
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                for (var c = 0; c < cols.length && c < vals.length; c++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 92,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: _colorFor(c).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            cols[c],
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _colorFor(c),
                            ),
                          ),
                        ),
                        Expanded(child: Text(vals[c])),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---- Tab 3: thuật ngữ -----------------------------------------------------

class _TermsTab extends StatelessWidget {
  const _TermsTab(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final terms = List<Map<String, dynamic>>.from(d['thuat_ngu'] ?? const []);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final t in terms)
          Card(
            child: ExpansionTile(
              shape: const Border(),
              title: Text(
                t['ten'],
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: (t['ten_khac'] as List?)?.isNotEmpty == true
                  ? Text('Còn gọi: ${(t['ten_khac'] as List).join(', ')}')
                  : null,
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(t['giai_thich'] ?? '', style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
      ],
    );
  }
}
