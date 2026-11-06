import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../ads.dart';
import '../favorites.dart';
import '../models.dart';
import 'audio_list_screen.dart';
import 'audio_player_screen.dart';
import 'library_screen.dart';
import 'story_screen.dart';

/// Mục "Yêu Thích": truyện chữ và truyện MP3 đã thả tim.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late final Future<List<Story>> _library = loadLibrary();

  @override
  void initState() {
    super.initState();
    Favorites.instance.load();
  }

  Future<void> _open(Favorite f) async {
    if (f.audio != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AudioPlayerScreen(story: f.audio!)),
      );
      return;
    }
    final s = (await _library).where((e) => e.dir == f.key).firstOrNull;
    if (s == null || !mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => StoryScreen(story: s)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Yêu Thích')),
      bottomNavigationBar: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [MiniPlayer(), BannerAdView()],
      ),
      body: ListenableBuilder(
        listenable: Favorites.instance,
        builder: (context, _) {
          final items = Favorites.instance.items;
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Chưa có mục nào.\nThả tim ♥ ở truyện hoặc MP3 bạn thích để xem lại ở đây.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 88),
            itemBuilder: (_, i) {
              final f = items[i];
              return ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                leading: f.audio != null
                    ? AudioCover(story: f.audio!)
                    : EmojiCover(seed: f.title, width: 56),
                title: Text(
                  f.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.notoSerif(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(f.audio != null ? 'Truyện MP3' : 'Truyện chữ'),
                trailing: IconButton(
                  tooltip: 'Bỏ yêu thích',
                  icon: Icon(Icons.favorite, color: scheme.primary),
                  onPressed: () => Favorites.instance.toggle(f),
                ),
                onTap: () => _open(f),
              );
            },
          );
        },
      ),
    );
  }
}
