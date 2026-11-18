import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads.dart';
import '../ai_film.dart';
import '../audio.dart';
import '../favorites.dart';
import '../models.dart';
import '../video.dart';
import 'ai_film_screens.dart';
import 'audio_list_screen.dart';
import 'audio_player_screen.dart';
import 'collection_screen.dart';
import 'favorites_screen.dart';
import 'reader_screen.dart';
import 'story_screen.dart';
import 'video_screens.dart';

/// Màn chính: thẻ "Đọc tiếp" + danh sách truyện trong thư viện.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final Future<List<Story>> _future = loadLibrary();

  /// Thẻ trên cùng: [_Resume] (đọc tiếp) hoặc [AudioStory] (nghe tiếp),
  /// theo việc làm gần nhất.
  late Future<Object?> _resume = _loadResume();
  late final Future<List<AudioStory>> _audio = AudioRepo.load();
  late final Future<List<AudioStory>> _ngn = NgnRepo.load();

  @override
  void initState() {
    super.initState();
    Favorites.instance.load();
  }

  String _query = '';

  Future<Object?> _loadResume() async {
    final prefs = await SharedPreferences.getInstance();
    final audio = prefs.getString('lastAudio');
    if (prefs.getString('lastKind') == 'listen' && audio != null) {
      return AudioStory.fromRow(jsonDecode(audio));
    }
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

  void _refreshResume() => setState(() {
    _resume = _loadResume();
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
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
          // Truyện đứng riêng trước, rồi tới các nhóm (vd "Truyện Ma Ngắn").
          final singles = <Story>[];
          final groups = <String, List<Story>>{};
          for (final s in snap.data!) {
            final c = s.collection;
            c == null ? singles.add(s) : (groups[c] ??= []).add(s);
          }
          for (final g in groups.values) {
            g.sort(
              (a, b) => (b.publishedAt ?? '').compareTo(a.publishedAt ?? ''),
            );
          }
          bool hit(String t) => q.isEmpty || normalize(t).contains(q);
          final stories = singles.where((s) => hit(s.title)).toList();
          final groupHits = {
            for (final e in groups.entries)
              if (hit(e.key) || e.value.any((s) => hit(s.title)))
                e.key: e.value,
          };
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              FutureBuilder<Object?>(
                future: _resume,
                builder: (_, r) => switch (r.data) {
                  final _Resume x => _ResumeCard(x, onBack: _refreshResume),
                  final AudioStory a => _ListenCard(a, onBack: _refreshResume),
                  _ => const SizedBox.shrink(),
                },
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
                  'Thư viện',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              // Số 1: Phim Ma AI.
              if (hit(kAiFilmName))
                _MenuTile(
                  name: kAiFilmName,
                  emoji: '👻',
                  pills: const [],
                  badges: const ['Độc đáo', 'Mới mẻ'],
                  highlight: true,
                  onTap: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => const AiFilmListScreen(),
                        ),
                      )
                      .then((_) => _refreshResume()),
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
              for (final e in groupHits.entries)
                _MenuTile(
                  name: e.key,
                  pills: [
                    '${e.value.length} truyện',
                    '${e.value.fold<int>(0, (n, s) => n + s.chapterCount)} chương',
                  ],
                  onTap: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) =>
                              CollectionScreen(name: e.key, stories: e.value),
                        ),
                      )
                      .then((_) => _refreshResume()),
                ),
              if (hit(kAudioName))
                FutureBuilder<List<AudioStory>>(
                  future: _audio,
                  builder: (_, a) => _MenuTile(
                    name: kAudioName,
                    pills: [
                      if (a.hasData) '${a.data!.length} truyện',
                      'Nghe online',
                    ],
                    onTap: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => const AudioListScreen(),
                          ),
                        )
                        .then((_) => _refreshResume()),
                  ),
                ),
              if (hit(kNgnName))
                FutureBuilder<List<AudioStory>>(
                  future: _ngn,
                  builder: (_, a) => _MenuTile(
                    name: kNgnName,
                    // Theo tên sẽ ra 💀, trùng mục MP3 ngay trên.
                    emoji: '🕯️',
                    pills: [
                      if (a.hasData) '${a.data!.length} truyện',
                      if (a.hasData)
                        '${a.data!.fold<int>(0, (n, s) => n + (s.embedded?.length ?? 0))} phần',
                      'Nghe online',
                    ],
                    onTap: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => const AudioListScreen(
                              title: kNgnName,
                              load: NgnRepo.load,
                              refresh: null,
                            ),
                          ),
                        )
                        .then((_) => _refreshResume()),
                  ),
                ),
              if (hit(kVideoName))
                _MenuTile(
                  name: kVideoName,
                  pills: ['${kChannels.length} kênh', 'YouTube'],
                  onTap: () => Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => const ChannelListScreen(),
                        ),
                      )
                      .then((_) => _refreshResume()),
                ),
              // Mục cuối: Yêu Thích.
              if (hit('Yêu Thích'))
                ListenableBuilder(
                  listenable: Favorites.instance,
                  builder: (_, _) => _MenuTile(
                    name: 'Yêu Thích',
                    pills: ['${Favorites.instance.items.length} mục'],
                    onTap: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => const FavoritesScreen(),
                          ),
                        )
                        .then((_) => _refreshResume()),
                  ),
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

/// Thẻ "Nghe tiếp": truyện MP3 nghe gần nhất, bấm vào là phát tiếp.
class _ListenCard extends StatelessWidget {
  const _ListenCard(this.s, {required this.onBack});

  final AudioStory s;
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
              MaterialPageRoute(builder: (_) => AudioPlayerScreen(story: s)),
            )
            .then((_) => onBack()),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              AudioCover(story: s, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nghe tiếp',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.notoSerif(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    FutureBuilder<(int, int, int)?>(
                      future: AudioProgress.position(s.id),
                      builder: (_, p) {
                        final v = p.data;
                        final pct = v == null || v.$3 <= 0
                            ? null
                            : (v.$2 * 100 / v.$3).round().clamp(0, 100);
                        return Text(
                          [kAudioName, if (pct != null) '$pct%'].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onPrimaryContainer.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Icon(Icons.headphones, color: scheme.primary, size: 36),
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
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmojiCover(seed: story.title),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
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
                        Pill('${story.chapterCount} chương'),
                        if (story.completed != null)
                          Pill(story.completed! ? 'Hoàn thành' : 'Đang ra'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một mục ở màn chính (nhóm truyện, MP3, Yêu Thích): bìa emoji + nhãn.
class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.name,
    required this.pills,
    required this.onTap,
    this.emoji,
    this.badges = const [],
    this.highlight = false,
  });

  final String? emoji;

  /// Tag nổi (màu đậm), đứng trước [pills].
  final List<String> badges;

  /// Mục nổi bật: khung viền màu, nền gradient, quầng sáng.
  final bool highlight;

  final String name;
  final List<String> pills;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final row = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: highlight
            ? const EdgeInsets.all(10)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmojiCover(seed: name, emoji: emoji),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      name.toUpperCase(),
                      style: GoogleFonts.notoSerif(
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.bold,
                        color: null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final b in badges) Pill(b, accent: true),
                        for (final p in pills) Pill(p),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!highlight) return row;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kHotRed, width: 1.5),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            kHotRed.withValues(alpha: 0.28),
            kHotRed.withValues(alpha: 0.06),
          ],
        ),
        boxShadow: [
          BoxShadow(color: kHotRed.withValues(alpha: 0.45), blurRadius: 16),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: row),
    );
  }
}

/// Đỏ tươi cho mục nổi bật (Phim Ma AI).
const kHotRed = Color(0xFFE53935);

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.accent = false});

  final String text;

  /// Màu đậm (tag nổi bật).
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent ? kHotRed : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: accent ? Colors.white : scheme.onSecondaryContainer,
          fontWeight: accent ? FontWeight.w600 : null,
        ),
      ),
    );
  }
}

/// Emoji vẽ bằng ảnh có sẵn (assets/emoji/[mã unicode].png, tạo từ font emoji
/// của Apple): Flutter trên iOS 26 vẽ emoji bằng font thành ô "?".
class EmojiImage extends StatelessWidget {
  const EmojiImage(this.emoji, {super.key, required this.size});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final code = emoji.runes
        .where((r) => r != 0xfe0f)
        .map((r) => r.toRadixString(16))
        .join('-');
    return Image.asset(
      'assets/emoji/$code.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Text(emoji, style: TextStyle(fontSize: size)),
    );
  }
}

/// Bộ emoji ma quái cho bìa các mục ở màn chính.
const kGhostEmojis = [
  '👻',
  '💀',
  '🎃',
  '🦇',
  '🕯️',
  '🧟',
  '🧛',
  '⚰️',
  '🪦',
  '🕸️',
  '👹',
  '🧙',
];

/// Khung bìa màu theme, giữa là 1 emoji ma — chọn cố định theo [seed].
class EmojiCover extends StatelessWidget {
  const EmojiCover({
    super.key,
    required this.seed,
    this.width = 72,
    this.emoji,
  });

  /// Gán cố định khi emoji theo [seed] trùng với mục bên cạnh.
  final String? emoji;

  final String seed;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final i = seed.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0x7fffffff);
    return Container(
      width: width,
      // Cao theo khối chữ bên phải (Row dùng IntrinsicHeight + stretch).
      constraints: BoxConstraints(minHeight: width),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.primary, width: 1.5),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [scheme.primary, const Color(0xFF2A0A14)],
        ),
      ),
      child: EmojiImage(
        emoji ?? kGhostEmojis[i % kGhostEmojis.length],
        size: width * 0.5,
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
