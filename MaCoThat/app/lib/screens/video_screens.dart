import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../ads.dart';
import '../audio.dart';
import '../video.dart';

/// Mục "Ma Video": chọn kênh.
class ChannelListScreen extends StatelessWidget {
  const ChannelListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(kVideoName)),
      bottomNavigationBar: const BannerAdView(),
      body: ListView.separated(
        itemCount: kChannels.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 88),
        itemBuilder: (_, i) {
          final c = kChannels[i];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primaryContainer,
              foregroundImage: NetworkImage(c.avatar),
              child: const Icon(Icons.smart_display),
            ),
            title: Text(
              c.name,
              style: GoogleFonts.notoSerif(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('${c.videoCount} video · YouTube'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => VideoListScreen(channel: c)),
            ),
          );
        },
      ),
    );
  }
}

/// Video của một kênh: mở ra lấy 15 video mới nhất (RSS), kéo xuống để làm
/// mới, nút "Tải tiếp" ở cuối lấy video cũ hơn qua API.
class VideoListScreen extends StatefulWidget {
  const VideoListScreen({super.key, required this.channel});

  final Channel channel;

  @override
  State<VideoListScreen> createState() => _VideoListScreenState();
}

class _VideoListScreenState extends State<VideoListScreen> {
  late final _repo = VideoRepo(widget.channel);
  bool _loading = true, _more = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await _repo.load();
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refresh() async {
    try {
      final n = await _repo.refresh();
      if (!mounted) return;
      setState(() => _error = null);
      _toast(n == 0 ? 'Chưa có video mới' : 'Đã thêm $n video mới');
    } catch (_) {
      _toast('Không tải được video mới. Kiểm tra kết nối mạng.');
    }
  }

  Future<void> _loadMore() async {
    setState(() => _more = true);
    try {
      final n = await _repo.loadMore();
      if (mounted && n == 0) _toast('Đã tải hết video của kênh');
    } catch (e) {
      _toast('Không tải thêm được: $e');
    }
    if (mounted) setState(() => _more = false);
  }

  void _toast(String s) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = widget.channel;
    final all = _repo.items;
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (all.isEmpty) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 48),
            const SizedBox(height: 8),
            Text(
              _error == null
                  ? 'Kênh chưa có video.'
                  : 'Không tải được danh sách video.',
            ),
            TextButton(
              onPressed: () {
                setState(() => _loading = true);
                _init();
              },
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    } else {
      final canMore = VideoRepo.canLoadMore && !_repo.apiDone;
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: all.length + 2,
          itemBuilder: (_, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Đã tải ${all.length} / ${c.videoCount} video · kéo xuống để lấy video mới',
                  style: TextStyle(color: scheme.outline, fontSize: 12),
                ),
              );
            }
            if (i == all.length + 1) {
              if (!canMore) return const SizedBox(height: 8);
              return Padding(
                padding: const EdgeInsets.all(16),
                child: _more
                    ? const Center(child: CircularProgressIndicator())
                    : FilledButton.tonalIcon(
                        icon: const Icon(Icons.expand_more),
                        label: const Text('Tải tiếp video cũ hơn'),
                        onPressed: _loadMore,
                      ),
              );
            }
            return _VideoRow(video: all[i - 1]);
          },
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      bottomNavigationBar: const BannerAdView(),
      body: body,
    );
  }
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({required this.video});

  final VideoItem video;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = video;
    return InkWell(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: v))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                v.thumb,
                width: 140,
                height: 79,
                fit: BoxFit.cover,
                cacheWidth: 420,
                errorBuilder: (_, _, _) => Container(
                  width: 140,
                  height: 79,
                  color: scheme.surfaceContainerHighest,
                  child: const Icon(Icons.smart_display),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.notoSerif(
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    v.dateText,
                    style: TextStyle(color: scheme.outline, fontSize: 12),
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

/// Xem một video YouTube ngay trong app (trình phát nhúng chính thức).
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({super.key, required this.video});

  final VideoItem video;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final _yt = YoutubePlayerController.fromVideoId(
    videoId: widget.video.id,
    autoPlay: true,
    params: const YoutubePlayerParams(
      showFullscreenButton: true,
      strictRelatedVideos: true,
    ),
  );

  @override
  void initState() {
    super.initState();
    // Đang nghe MP3 thì tạm dừng để không chồng tiếng.
    AudioController.instance.player.pause();
  }

  @override
  void dispose() {
    _yt.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(kVideoName)),
      body: ListView(
        children: [
          YoutubePlayer(controller: _yt),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              v.title,
              style: GoogleFonts.notoSerif(
                fontSize: 19,
                height: 1.35,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(v.dateText, style: TextStyle(color: scheme.outline)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Mở bằng YouTube'),
              onPressed: () => launchUrl(
                Uri.parse(v.url),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
