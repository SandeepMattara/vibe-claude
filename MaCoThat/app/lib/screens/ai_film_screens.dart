import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../ads.dart';
import '../ai_film.dart';
import '../audio.dart';
import 'library_screen.dart';

/// Mục "Phim Ma AI Có Thật": hiện danh sách đã lưu, rồi tải mới từ
/// archive.org; kéo xuống để làm mới.
class AiFilmListScreen extends StatefulWidget {
  const AiFilmListScreen({super.key});

  @override
  State<AiFilmListScreen> createState() => _AiFilmListScreenState();
}

class _AiFilmListScreenState extends State<AiFilmListScreen> {
  List<AiFilm> _items = AiFilmRepo.items;

  /// Đang tự cập nhật lúc mở mục (thanh chạy dưới tiêu đề).
  bool _syncing = true;

  @override
  void initState() {
    super.initState();
    AiFilmRepo.cached().then((v) {
      if (mounted) setState(() => _items = v);
      _refresh(quiet: true);
    });
  }

  Future<void> _refresh({bool quiet = false}) async {
    final before = {for (final f in _items) f.id};
    if (mounted) setState(() => _syncing = true);
    try {
      final v = await AiFilmRepo.refresh();
      if (!mounted) return;
      setState(() => _items = v);
      final n = v.where((f) => !before.contains(f.id)).length;
      if (!quiet || n > 0) {
        _toast(n == 0 ? 'Chưa có phim mới' : 'Có $n phim mới');
      }
    } catch (_) {
      if (!quiet && mounted) {
        _toast('Không tải được danh sách. Kiểm tra kết nối mạng.');
      }
    }
    if (mounted) setState(() => _syncing = false);
  }

  void _toast(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(kAiFilmName),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: _syncing
              ? const LinearProgressIndicator(minHeight: 3)
              : const SizedBox(height: 3),
        ),
      ),
      bottomNavigationBar: const BannerAdView(),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: _items.length,
          separatorBuilder: (_, _) => const Divider(height: 1, indent: 102),
          itemBuilder: (_, i) {
            final f = _items[i];
            return InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AiFilmPlayerScreen(film: f)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        EmojiCover(seed: f.id, width: 72),
                        const Positioned(
                          right: 4,
                          bottom: 4,
                          child: Icon(
                            Icons.play_circle_fill,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.notoSerif(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            f.dateText,
                            style: TextStyle(
                              color: scheme.outline,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Xem một phim (MP4 trên archive.org): chạm để tạm dừng / phát tiếp.
class AiFilmPlayerScreen extends StatefulWidget {
  const AiFilmPlayerScreen({super.key, required this.film});

  final AiFilm film;

  @override
  State<AiFilmPlayerScreen> createState() => _AiFilmPlayerScreenState();
}

class _AiFilmPlayerScreenState extends State<AiFilmPlayerScreen> {
  VideoPlayerController? _c;
  Object? _error;
  bool _fullscreen = false;

  @override
  void initState() {
    super.initState();
    // Đang nghe MP3 thì tạm dừng để không chồng tiếng.
    AudioController.instance.player.pause();
    _open();
  }

  Future<void> _open() async {
    try {
      final url = await widget.film.videoUrl();
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      if (!mounted) return c.dispose();
      c.addListener(() {
        if (mounted) setState(() {});
      });
      setState(() => _c = c);
      c.play();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _toggle() {
    final c = _c;
    if (c == null) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      if (c.value.position >= c.value.duration) c.seekTo(Duration.zero);
      c.play();
    }
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  void _toggleFullscreen() {
    setState(() => _fullscreen = !_fullscreen);
    if (_fullscreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  void dispose() {
    if (_fullscreen) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.film;
    final c = _c;
    Widget video;
    if (_error != null) {
      video = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off, size: 48, color: Colors.white70),
          const SizedBox(height: 8),
          const Text(
            'Không phát được phim.',
            style: TextStyle(color: Colors.white70),
          ),
          TextButton(
            onPressed: () {
              setState(() => _error = null);
              _open();
            },
            child: const Text('Thử lại'),
          ),
        ],
      );
    } else if (c == null) {
      video = _Loading(film: f);
    } else {
      video = GestureDetector(
        onTap: _toggle,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: c.value.aspectRatio,
              child: VideoPlayer(c),
            ),
            if (c.value.isBuffering)
              const SizedBox(
                width: 48,
                height: 48,
                child: CircularProgressIndicator(color: Colors.white70),
              )
            else if (!c.value.isPlaying)
              const Icon(
                Icons.play_circle_fill,
                color: Colors.white70,
                size: 72,
              ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Mở trên archive.org',
            icon: const Icon(Icons.open_in_new),
            onPressed: () => launchUrl(
              Uri.parse(f.page),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: Center(child: video)),
            if (c != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      color: Colors.white,
                      icon: Icon(
                        c.value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                      onPressed: _toggle,
                    ),
                    Expanded(
                      child: VideoProgressIndicator(
                        c,
                        allowScrubbing: true,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        colors: VideoProgressColors(
                          playedColor: Theme.of(context).colorScheme.primary,
                          bufferedColor: Colors.white38,
                          backgroundColor: Colors.white12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_fmt(c.value.position)} / ${_fmt(c.value.duration)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    IconButton(
                      color: Colors.white,
                      icon: Icon(
                        _fullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                      ),
                      onPressed: _toggleFullscreen,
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

/// Màn chờ lúc mở phim, cùng kiểu trình phát Audio Ma: đĩa xoay quanh bìa,
/// tên phim, nút Play quay vòng tải.
class _Loading extends StatefulWidget {
  const _Loading({required this.film});

  final AiFilm film;

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading>
    with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  )..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const size = 240.0;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RotationTransition(
            turns: _spin,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [Color(0xFF2A2A2A), Color(0xFF0A0A0A)],
                ),
                border: Border.all(color: scheme.primary, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.35),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Rãnh đĩa.
                  for (final r in [0.92, 0.82, 0.72, 0.62])
                    Container(
                      width: size * r,
                      height: size * r,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white10),
                      ),
                    ),
                  ClipOval(
                    child: SizedBox(
                      width: size * 0.5,
                      height: size * 0.5,
                      child: EmojiCover(
                        seed: widget.film.id,
                        width: size * 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            widget.film.title,
            textAlign: TextAlign.center,
            style: GoogleFonts.notoSerif(
              color: Colors.white,
              fontSize: 22,
              height: 1.3,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [kAiFilmName, widget.film.dateText].join(' · '),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54),
          ),
          const SizedBox(height: 24),
          const SizedBox(
            width: 72,
            height: 72,
            child: Padding(
              padding: EdgeInsets.all(18),
              child: CircularProgressIndicator(),
            ),
          ),
          const Text('Đang tải phim…', style: TextStyle(color: Colors.white54)),
        ],
      ),
    );
  }
}
