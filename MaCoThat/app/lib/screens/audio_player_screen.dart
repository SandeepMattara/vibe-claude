import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';

import '../ads.dart';
import '../audio.dart';
import '../favorites.dart';
import 'audio_list_screen.dart';

String _fmt(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Màn nghe một truyện MP3.
class AudioPlayerScreen extends StatefulWidget {
  const AudioPlayerScreen({super.key, required this.story});

  final AudioStory story;

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  final _c = AudioController.instance;
  List<AudioTrack>? _tracks;
  Object? _error;
  bool _heard = false;

  AudioStory get s => widget.story;

  @override
  void initState() {
    super.initState();
    Favorites.instance.load();
    _start();
    AudioProgress.heard().then((h) {
      if (mounted) setState(() => _heard = h.contains(s.id));
    });
  }

  /// Màn hiện ngay; lấy link MP3 rồi tự phát, lỗi thì báo ngay dưới nút.
  Future<void> _start() async {
    setState(() => _error = null);
    // Đang phát truyện khác thì dừng lại cho khỏi lẫn.
    if (_c.story != null && _c.story!.id != s.id) await _c.player.pause();
    try {
      final t = await AudioRepo.tracks(s);
      if (!mounted) return;
      setState(() => _tracks = t);
      await _c.open(s, t);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggleHeard() async {
    setState(() => _heard = !_heard);
    await AudioProgress.setHeard(s.id, _heard);
  }

  /// "Bỏ đã nghe, nghe lại": bỏ dấu đã nghe + phát lại từ đầu.
  Future<void> _listenAgain() async {
    if (_heard) await _toggleHeard();
    await _c.restart();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(
        title: const Text('Đang nghe'),
        actions: [
          ListenableBuilder(
            listenable: Favorites.instance,
            builder: (_, _) {
              final fav = Favorites.instance.has('audio:${s.id}');
              return IconButton(
                tooltip: fav ? 'Bỏ yêu thích' : 'Yêu thích',
                icon: Icon(
                  fav ? Icons.favorite : Icons.favorite_border,
                  color: fav ? scheme.primary : null,
                ),
                onPressed: () => Favorites.instance.toggle(Favorite.audio(s)),
              );
            },
          ),
          IconButton(
            tooltip: _heard ? 'Bỏ đánh dấu đã nghe' : 'Đánh dấu đã nghe',
            icon: Icon(
              _heard ? Icons.check_circle : Icons.check_circle_outline,
              color: _heard ? scheme.primary : null,
            ),
            onPressed: _toggleHeard,
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          final tracks = _tracks ?? const <AudioTrack>[];
          // Sẵn sàng = đã lấy link và trình phát đang giữ đúng truyện này.
          final ready = _tracks != null && _c.story?.id == s.id;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              Center(
                child: _PlayingDisc(player: _c.player, story: s),
              ),
              const SizedBox(height: 12),
              _Equalizer(player: _c.player),
              const SizedBox(height: 20),
              Text(
                s.title,
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSerif(
                  fontSize: 22,
                  height: 1.3,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                [?s.mc, s.dateText].join(' · '),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.outline),
              ),
              const SizedBox(height: 20),
              _Controls(c: _c, ready: ready),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    children: [
                      Text(
                        'Không tải được truyện. Kiểm tra kết nối mạng.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.error),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Thử lại'),
                        onPressed: _start,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.replay),
                  label: Text(
                    _heard ? 'Bỏ đã nghe, nghe lại' : 'Nghe lại từ đầu',
                  ),
                  onPressed: _listenAgain,
                ),
              ),
              if (tracks.length > 1) ...[
                const SizedBox(height: 8),
                Text(
                  'Các phần (${tracks.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.primary,
                  ),
                ),
                StreamBuilder<int?>(
                  stream: _c.player.currentIndexStream,
                  builder: (_, idx) => Column(
                    children: [
                      for (final (i, t) in tracks.indexed)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          selected: idx.data == i,
                          leading: Icon(
                            idx.data == i
                                ? Icons.graphic_eq
                                : Icons.play_circle_outline,
                          ),
                          title: Text(
                            t.title.isEmpty ? 'Phần ${i + 1}' : t.title,
                          ),
                          onTap: () => _c.player.seek(Duration.zero, index: i),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.c, required this.ready});

  final AudioController c;

  /// false: đang lấy link — vẫn hiện đủ nút, nút Play quay vòng tải.
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final p = c.player;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        _SeekBar(player: p, ready: ready),
        StreamBuilder<PlayerState>(
          stream: p.playerStateStream,
          builder: (_, st) {
            final playing = st.data?.playing ?? false;
            final busy =
                !ready ||
                st.data?.processingState == ProcessingState.loading ||
                st.data?.processingState == ProcessingState.buffering;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Lùi 15 giây',
                  iconSize: 32,
                  icon: const Icon(Icons.replay_10),
                  onPressed: !ready
                      ? null
                      : () => p.seek(
                          p.position - const Duration(seconds: 15) <
                                  Duration.zero
                              ? Duration.zero
                              : p.position - const Duration(seconds: 15),
                        ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 72,
                  height: 72,
                  child: busy
                      ? const Padding(
                          padding: EdgeInsets.all(18),
                          child: CircularProgressIndicator(),
                        )
                      : IconButton.filled(
                          iconSize: 40,
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                          onPressed: playing ? p.pause : p.play,
                        ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  tooltip: 'Tới 30 giây',
                  iconSize: 32,
                  icon: const Icon(Icons.forward_30),
                  onPressed: !ready
                      ? null
                      : () => p.seek(p.position + const Duration(seconds: 30)),
                ),
              ],
            );
          },
        ),
        StreamBuilder<double>(
          stream: p.speedStream,
          builder: (_, sp) {
            final speed = sp.data ?? 1;
            return TextButton(
              onPressed: () {
                const steps = [0.75, 1.0, 1.25, 1.5, 2.0];
                final i = steps.indexWhere((x) => x >= speed - 0.01);
                p.setSpeed(steps[(i + 1) % steps.length]);
              },
              child: Text(
                'Tốc độ ${speed.toStringAsFixed(speed % 1 == 0 ? 0 : 2)}x',
                style: TextStyle(color: scheme.primary),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Thanh "đang phát" nhỏ ở dưới các màn danh sách.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AudioController.instance;
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.story;
        if (s == null) return const SizedBox.shrink();
        final playing = c.player.playing;
        return Material(
          color: scheme.primaryContainer,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => AudioPlayerScreen(story: s)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Row(
                children: [
                  AudioCover(story: s, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    color: scheme.onPrimaryContainer,
                    onPressed: playing ? c.player.pause : c.player.play,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Đĩa than xoay quanh ảnh bìa: phát thì xoay, dừng thì đứng,
/// tốc độ xoay theo tốc độ phát.
class _PlayingDisc extends StatefulWidget {
  const _PlayingDisc({required this.player, required this.story});

  final AudioPlayer player;
  final AudioStory story;

  @override
  State<_PlayingDisc> createState() => _PlayingDiscState();
}

class _PlayingDiscState extends State<_PlayingDisc>
    with SingleTickerProviderStateMixin {
  // 1 vòng / 8 giây ở tốc độ 1x.
  static const _base = 8000;
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _base),
  );
  late final _subs = [
    widget.player.playingStream.listen((_) => _sync()),
    widget.player.speedStream.listen((_) => _sync()),
  ];

  @override
  void initState() {
    super.initState();
    _subs;
    _sync();
  }

  void _sync() {
    final p = widget.player;
    _spin.duration = Duration(milliseconds: (_base / p.speed).round());
    if (p.playing) {
      // repeat() lấy duration mới, chạy tiếp từ góc hiện tại.
      _spin.repeat();
    } else {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const size = 240.0;
    return RotationTransition(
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
              child: AudioCover(story: widget.story, size: size * 0.5),
            ),
            // Lỗ giữa đĩa.
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surface,
                border: Border.all(color: scheme.primary, width: 2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thanh sóng nhạc nhảy khi đang phát, nhanh hơn khi tăng tốc độ.
class _Equalizer extends StatefulWidget {
  const _Equalizer({required this.player});

  final AudioPlayer player;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer>
    with SingleTickerProviderStateMixin {
  static const _bars = 15;
  late final _tick = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addListener(() => setState(() => _t += _dt()));
  late final _subs = [
    widget.player.playingStream.listen(
      (p) => p ? _tick.repeat() : _tick.stop(),
    ),
  ];
  double _t = 0;
  int _last = 0;

  double _dt() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final d = _last == 0 ? 0 : (now - _last) / 1000;
    _last = now;
    return d * widget.player.speed;
  }

  @override
  void initState() {
    super.initState();
    _subs;
    if (widget.player.playing) _tick.repeat();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final playing = widget.player.playing;
    return SizedBox(
      height: 36,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < _bars; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 5,
              // Dừng: thanh thấp đứng yên; phát: dao động lệch pha từng thanh.
              height: playing
                  ? 6 +
                        30 *
                            (0.5 + 0.5 * math.sin(_t * (5 + i % 4) + i * 1.3))
                                .abs()
                  : 6,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(
                  alpha: 0.5 + 0.5 * (i % 3) / 2,
                ),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}

/// Thanh tua: phần đã tải hiện nhạt phía trước. Kéo tới đâu chỉ tua khi thả
/// tay (không bắn liên tục yêu cầu tải), chưa tải tới thì chờ tải rồi phát.
class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.player, required this.ready});

  final AudioPlayer player;
  final bool ready;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final p = widget.player;
    return StreamBuilder<Duration>(
      stream: p.positionStream,
      builder: (_, pos) {
        // Chưa sẵn sàng: thanh tua về 0, không hiện thời gian truyện cũ.
        final ready = widget.ready;
        final d = ready ? p.duration ?? Duration.zero : Duration.zero;
        final max = d.inMilliseconds.toDouble();
        final v = ready ? pos.data ?? Duration.zero : Duration.zero;
        final shown = _drag ?? v.inMilliseconds.clamp(0, max).toDouble();
        final buffered = ready
            ? p.bufferedPosition.inMilliseconds.clamp(0, max).toDouble()
            : 0.0;
        return Column(
          children: [
            Slider(
              value: max <= 0 ? 0 : shown.clamp(0, max),
              secondaryTrackValue: max <= 0 ? null : buffered,
              max: max <= 0 ? 1 : max,
              onChanged: !ready || max <= 0
                  ? null
                  : (x) => setState(() => _drag = x),
              onChangeEnd: !ready || max <= 0
                  ? null
                  : (x) {
                      p.seek(Duration(milliseconds: x.round()));
                      setState(() => _drag = null);
                    },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_fmt(Duration(milliseconds: shown.round()))),
                  Text(_fmt(d)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
