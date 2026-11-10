import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../ads.dart';
import '../audio.dart';
import '../favorites.dart';
import '../models.dart';
import 'audio_player_screen.dart';
import 'library_screen.dart';

/// Danh sách truyện MP3, phân trang, kéo xuống để lấy truyện mới.
class AudioListScreen extends StatefulWidget {
  const AudioListScreen({
    super.key,
    this.title = kAudioName,
    this.load = AudioRepo.load,
    this.refresh = AudioRepo.refresh,
  });

  final String title;
  final Future<List<AudioStory>> Function() load;

  /// null = nguồn cố định, không kéo để lấy truyện mới.
  final Future<int> Function()? refresh;

  @override
  State<AudioListScreen> createState() => _AudioListScreenState();
}

class _AudioListScreenState extends State<AudioListScreen> {
  static const _perPage = 20;
  final _scroll = ScrollController();
  List<AudioStory> _all = [];
  bool _loading = true;
  String _query = '';
  int _page = 0;
  Set<int> _heard = {};
  Map<int, (int, int, int)> _pos = {};

  @override
  void initState() {
    super.initState();
    Favorites.instance.load();
    _init();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final all = await widget.load();
    if (!mounted) return;
    setState(() {
      _all = all;
      _loading = false;
    });
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final heard = await AudioProgress.heard();
    final pos = await AudioProgress.allPositions();
    if (mounted) {
      setState(() {
        _heard = heard;
        _pos = pos;
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final n = await widget.refresh!();
      final all = await widget.load();
      if (!mounted) return;
      setState(() => _all = all);
      _toast(n == 0 ? 'Chưa có truyện mới' : 'Đã thêm $n truyện mới');
    } catch (e) {
      _toast('Không tải được truyện mới. Kiểm tra kết nối mạng.');
    }
  }

  void _toast(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  List<AudioStory> get _filtered {
    final q = normalize(_query.trim());
    if (q.isEmpty) return _all;
    return _all
        .where((s) => normalize('${s.title} ${s.mc ?? ''}').contains(q))
        .toList();
  }

  void _goPage(int p) {
    setState(() => _page = p);
    if (_scroll.hasClients) _scroll.jumpTo(0);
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
    if (_page >= pages) _page = pages - 1;
    final start = _page * _perPage;
    final items = all.sublist(start, (start + _perPage).clamp(0, all.length));
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: SearchBar(
                    hintText: 'Tìm trong ${_all.length} truyện, tên MC…',
                    leading: const Icon(Icons.search),
                    elevation: const WidgetStatePropertyAll(0),
                    onChanged: (v) {
                      _query = v;
                      _goPage(0);
                    },
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    // Nguồn cố định: kéo xuống chỉ tải lại trạng thái nghe.
                    onRefresh: widget.refresh == null ? _loadStatus : _refresh,
                    child: ListenableBuilder(
                      listenable: Favorites.instance,
                      builder: (context, _) => ListView.separated(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, indent: 88),
                        itemBuilder: (_, i) => _row(theme, items[i]),
                      ),
                    ),
                  ),
                ),
                const MiniPlayer(),
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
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

  Widget _row(ThemeData theme, AudioStory s) {
    final scheme = theme.colorScheme;
    final heard = _heard.contains(s.id);
    final pos = _pos[s.id];
    final fav = Favorites.instance.has('audio:${s.id}');
    final pct = pos == null || pos.$3 <= 0
        ? null
        : (pos.$2 * 100 / pos.$3).round().clamp(0, 100);
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      leading: AudioCover(story: s),
      title: Text(
        s.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.notoSerif(
          fontWeight: FontWeight.w600,
          color: heard ? scheme.outline : null,
        ),
      ),
      subtitle: Text(
        [
          if (heard)
            'Đã nghe'
          else if (pos != null)
            'Đang nghe${pct == null ? '' : ' · $pct%'}',
          ?s.mc,
          s.dateText,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: !heard && pos != null ? scheme.primary : null),
      ),
      trailing: IconButton(
        tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
        icon: Icon(
          fav ? Icons.favorite : Icons.favorite_border,
          color: fav ? scheme.primary : scheme.outline,
        ),
        onPressed: () => Favorites.instance.toggle(Favorite.audio(s)),
      ),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => AudioPlayerScreen(story: s)))
          .then((_) => _loadStatus()),
    );
  }
}

/// Ảnh bìa vuông nhỏ của truyện MP3 (cần mạng), lỗi thì hiện 🎧.
class AudioCover extends StatelessWidget {
  const AudioCover({super.key, required this.story, this.size = 56});

  final AudioStory story;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [scheme.primary, const Color(0xFF2A0A14)],
        ),
      ),
      child: EmojiImage('🎧', size: size * 0.45),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: story.image == null
          ? fallback
          : Image.network(
              story.image!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * 3).round(),
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (_, child, p) => p == null ? child : fallback,
            ),
    );
  }
}
