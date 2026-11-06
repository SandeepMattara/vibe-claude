import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../ads.dart';
import '../favorites.dart';
import '../models.dart';
import 'library_screen.dart';
import 'reader_screen.dart';

/// Giới thiệu truyện + mục lục.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.story});

  final Story story;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  late final Future<StoryDetail> _future = loadStory(widget.story);
  Set<int> _read = {};
  (int, double)? _last;
  Map<int, double> _pos = {};
  String _query = '';
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final read = await Progress.readChapters(widget.story.dir);
    final last = await Progress.last(widget.story.dir);
    final pos = await Progress.positions(widget.story.dir);
    if (mounted) {
      setState(() {
        _read = read;
        _last = last;
        _pos = pos;
      });
    }
  }

  Future<void> _toggleRead(int index, bool read) async {
    setState(() => read ? _read.add(index) : _read.remove(index));
    await Progress.setRead(widget.story.dir, index, read);
  }

  void _open(StoryDetail d, int index, {bool resume = false}) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) =>
                ReaderScreen(detail: d, index: index, resume: resume),
          ),
        )
        .then((_) => _loadProgress());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(
        title: const Text('Mục lục'),
        actions: [
          ListenableBuilder(
            listenable: Favorites.instance,
            builder: (_, _) {
              final fav = Favorites.instance.has('story:${widget.story.dir}');
              return IconButton(
                tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
                icon: Icon(
                  fav ? Icons.favorite : Icons.favorite_border,
                  color: fav ? Theme.of(context).colorScheme.primary : null,
                ),
                onPressed: () => Favorites.instance.toggle(
                  Favorite.story(widget.story.dir, widget.story.title),
                ),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<StoryDetail>(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!;
          final s = d.story;
          final q = normalize(_query.trim());
          final chapters = q.isEmpty
              ? d.chapters
              : d.chapters
                    .where(
                      (c) => normalize('${c.index} ${c.title}').contains(q),
                    )
                    .toList();
          final last = _last;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StoryCover(story: s, width: 96),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.title,
                              style: GoogleFonts.notoSerif(
                                fontSize: 18,
                                height: 1.35,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${d.chapters.length} chương',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                            Text(
                              'Đã đọc ${_read.length}/${d.chapters.length}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: Icon(
                            last == null ? Icons.play_arrow : Icons.bookmark,
                          ),
                          label: Text(
                            last == null
                                ? 'Đọc từ đầu'
                                : 'Đọc tiếp chương ${last.$1}',
                          ),
                          onPressed: () => last == null
                              ? _open(d, d.chapters.first.index)
                              : _open(d, last.$1, resume: true),
                        ),
                      ),
                      if (last != null) ...[
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => _open(d, d.chapters.first.index),
                          child: const Text('Từ đầu'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (s.description.isNotEmpty)
                SliverToBoxAdapter(
                  child: InkWell(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        s.description,
                        maxLines: _expanded ? null : 3,
                        overflow: _expanded ? null : TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Tìm chương…',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
              ),
              SliverList.separated(
                itemCount: chapters.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 64),
                itemBuilder: (_, i) {
                  final c = chapters[i];
                  final read = _read.contains(c.index);
                  // Đã đánh dấu đọc xong thì không coi là "đang đọc" nữa.
                  final current = last?.$1 == c.index && !read;
                  final at = read ? null : _pos[c.index];
                  final pct = at == null ? 0 : (at * 100).round();
                  return ListTile(
                    visualDensity: const VisualDensity(vertical: -3),
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: current
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                      // Chương đang đọc dở: mũi tên thay cho số chương.
                      child: current
                          ? Icon(
                              Icons.arrow_forward,
                              size: 20,
                              color: theme.colorScheme.onPrimary,
                            )
                          : Text(
                              '${c.index}',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                    ),
                    title: Text(
                      c.title,
                      style: TextStyle(
                        color: read && !current
                            ? theme.colorScheme.outline
                            : null,
                        fontWeight: current ? FontWeight.bold : null,
                      ),
                    ),
                    subtitle: Text(
                      current
                          ? (pct > 0 ? 'Đang đọc · $pct%' : 'Đang đọc')
                          : pct > 0
                          ? 'Đọc dở · $pct%'
                          : '${c.minutes} phút đọc',
                      style: current || pct > 0
                          ? TextStyle(color: theme.colorScheme.primary)
                          : null,
                    ),
                    trailing: IconButton(
                      tooltip: read ? 'Bỏ đánh dấu đã đọc' : 'Đánh dấu đã đọc',
                      icon: Icon(
                        read
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: read
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outlineVariant,
                      ),
                      onPressed: () => _toggleRead(c.index, !read),
                    ),
                    // Chương đang đọc dở: mở lại đúng chỗ đang đọc.
                    onTap: () => _open(d, c.index),
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }
}
