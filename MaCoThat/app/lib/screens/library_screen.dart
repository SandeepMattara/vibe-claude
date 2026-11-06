import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models.dart';
import 'reader_screen.dart';
import 'story_screen.dart';

/// Màn chính: thẻ "Đọc tiếp" + danh sách truyện trong thư viện.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final Future<List<Story>> _future = loadLibrary();
  late Future<_Resume?> _resume = _loadResume();
  String _query = '';

  Future<_Resume?> _loadResume() async {
    final dir = await Progress.lastStory();
    if (dir == null) return null;
    final s = (await _future).where((e) => e.dir == dir).firstOrNull;
    if (s == null) return null;
    final d = await loadStory(s);
    final last = await Progress.last(dir);
    if (last == null) return null;
    final ref = d.chapters.where((c) => c.index == last.$1).firstOrNull;
    return ref == null ? null : _Resume(d, ref);
  }

  void _refreshResume() => setState(() => _resume = _loadResume());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Text(
            'Ma Có Thật',
            style: GoogleFonts.notoSerif(fontWeight: FontWeight.bold),
          ),
        ),
      ),
      body: FutureBuilder<List<Story>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Không đọc được dữ liệu: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final q = normalize(_query.trim());
          final stories = snap.data!
              .where((s) => q.isEmpty || normalize(s.title).contains(q))
              .toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              FutureBuilder<_Resume?>(
                future: _resume,
                builder: (_, r) => r.data == null
                    ? const SizedBox.shrink()
                    : _ResumeCard(r.data!, onBack: _refreshResume),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SearchBar(
                  hintText: 'Tìm truyện…',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  'Thư viện (${stories.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              for (final s in stories)
                _StoryTile(
                  story: s,
                  onTap: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => StoryScreen(story: s),
                        ),
                      )
                      .then((_) => _refreshResume()),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Resume {
  _Resume(this.detail, this.chapter);

  final StoryDetail detail;
  final ChapterRef chapter;
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard(this.r, {required this.onBack});

  final _Resume r;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      color: scheme.primaryContainer,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (_) => ReaderScreen(
                  detail: r.detail,
                  index: r.chapter.index,
                  resume: true,
                ),
              ),
            )
            .then((_) => onBack()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.bookmark, color: scheme.primary, size: 32),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đọc tiếp',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.chapter.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.notoSerif(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    Text(
                      'Chương ${r.chapter.index}/${r.detail.chapters.length} · ${r.detail.story.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onPrimaryContainer.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.play_circle_fill, color: scheme.primary, size: 36),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({required this.story, required this.onTap});

  final Story story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StoryCover(story: story, width: 72),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    story.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSerif(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      _Pill('${story.chapterCount} chương'),
                      _Pill(story.completed ? 'Hoàn thành' : 'Đang ra'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, color: scheme.onSecondaryContainer),
      ),
    );
  }
}

/// Ảnh bìa từ nguồn (cần mạng); không tải được thì vẽ bìa chữ.
class StoryCover extends StatelessWidget {
  const StoryCover({super.key, required this.story, required this.width});

  final Story story;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = width * 1.5;
    final fallback = Container(
      width: width,
      height: h,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [scheme.primary, const Color(0xFF2A0A14)],
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        story.title,
        textAlign: TextAlign.center,
        maxLines: 5,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.notoSerif(
          color: Colors.white,
          fontSize: width / 7,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: story.cover == null
          ? fallback
          : Image.network(
              story.cover!,
              width: width,
              height: h,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (_, child, p) => p == null ? child : fallback,
            ),
    );
  }
}
