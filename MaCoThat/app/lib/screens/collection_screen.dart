import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../ads.dart';
import '../models.dart';
import 'library_screen.dart';
import 'story_screen.dart';

/// Danh sách truyện trong một nhóm (vd "Truyện Ma Ngắn"), có phân trang.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    super.key,
    required this.name,
    required this.stories,
  });

  final String name;

  /// Đã sắp mới nhất trước.
  final List<Story> stories;

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  static const _perPage = 20;
  final _scroll = ScrollController();
  String _query = '';
  int _page = 0;
  Map<String, _Status> _status = {};

  List<Story> get _filtered {
    final q = normalize(_query.trim());
    if (q.isEmpty) return widget.stories;
    return widget.stories.where((s) => normalize(s.title).contains(q)).toList();
  }

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Trạng thái đọc của các truyện trên trang hiện tại.
  Future<void> _loadStatus() async {
    final list = _pageItems(_filtered);
    final out = <String, _Status>{};
    for (final s in list) {
      final read = await Progress.readChapters(s.dir);
      if (read.length >= s.chapterCount && s.chapterCount > 0) {
        out[s.dir] = _Status.read;
      } else if (read.isNotEmpty || await Progress.last(s.dir) != null) {
        out[s.dir] = _Status.reading;
      }
    }
    if (mounted) setState(() => _status = out);
  }

  List<Story> _pageItems(List<Story> all) {
    final start = _page * _perPage;
    if (start >= all.length) return const [];
    return all.sublist(start, (start + _perPage).clamp(0, all.length));
  }

  void _goPage(int p) {
    setState(() => _page = p);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _loadStatus();
  }

  Future<void> _pickPage(int pages) async {
    final ctrl = TextEditingController(text: '${_page + 1}');
    final p = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tới trang'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(helperText: '1 – $pages'),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text)),
            child: const Text('Đi'),
          ),
        ],
      ),
    );
    if (p != null) _goPage((p - 1).clamp(0, pages - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = _filtered;
    final pages = (all.length / _perPage).ceil().clamp(1, 99999);
    final items = _pageItems(all);
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SearchBar(
              hintText: 'Tìm trong ${widget.stories.length} truyện…',
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: (v) {
                _query = v;
                _goPage(0);
              },
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('Không có truyện nào'))
                : ListView.separated(
                    controller: _scroll,
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (_, i) {
                      final s = items[i];
                      final st = _status[s.dir];
                      return ListTile(
                        visualDensity: const VisualDensity(vertical: -1),
                        title: Text(
                          s.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.notoSerif(
                            fontWeight: FontWeight.w600,
                            color: st == _Status.read
                                ? theme.colorScheme.outline
                                : null,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Pill('${s.chapterCount} chương'),
                              Pill('${s.minutes} phút'),
                              if (st == _Status.reading) const Pill('Đang đọc'),
                            ],
                          ),
                        ),
                        trailing: st == _Status.read
                            ? Icon(
                                Icons.check_circle,
                                color: theme.colorScheme.primary,
                              )
                            : st == _Status.reading
                            ? Icon(
                                Icons.arrow_forward,
                                color: theme.colorScheme.primary,
                              )
                            : null,
                        onTap: () => Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (_) => StoryScreen(story: s),
                              ),
                            )
                            .then((_) => _loadStatus()),
                      );
                    },
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Trang đầu',
                  icon: const Icon(Icons.first_page),
                  onPressed: _page > 0 ? () => _goPage(0) : null,
                ),
                IconButton(
                  tooltip: 'Trang trước',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _page > 0 ? () => _goPage(_page - 1) : null,
                ),
                Expanded(
                  child: TextButton(
                    onPressed: pages > 1 ? () => _pickPage(pages) : null,
                    child: Text('Trang ${_page + 1} / $pages'),
                  ),
                ),
                IconButton(
                  tooltip: 'Trang sau',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _page < pages - 1
                      ? () => _goPage(_page + 1)
                      : null,
                ),
                IconButton(
                  tooltip: 'Trang cuối',
                  icon: const Icon(Icons.last_page),
                  onPressed: _page < pages - 1
                      ? () => _goPage(pages - 1)
                      : null,
                ),
              ],
            ),
          ),
          const BannerAdView(),
        ],
      ),
    );
  }
}

enum _Status { reading, read }
