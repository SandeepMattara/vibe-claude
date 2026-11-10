import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:html/parser.dart' show parseFragment;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ads.dart';
import '../loi_chua.dart';
import '../notifications.dart';
import '../piper_tts.dart';

String _fmtDate(DateTime d) =>
    '${['Chúa Nhật', 'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy'][d.weekday % 7]}, '
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Tab "Lời Chúa": thẻ hôm nay + danh sách các ngày trước.
class LoiChuaScreen extends StatefulWidget {
  const LoiChuaScreen({super.key});

  @override
  State<LoiChuaScreen> createState() => _LoiChuaScreenState();
}

class _LoiChuaScreenState extends State<LoiChuaScreen>
    with AutomaticKeepAliveClientMixin {
  final _items = <LoiChuaItem>[];
  LoiChuaArticle? _today;
  Object? _error;
  int _page = 0;
  bool _loadingMore = false, _end = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final first = await fetchList(1);
      final today = await fetchToday(first);
      // Thông báo sáng mai dùng câu Lời Chúa mới nhất.
      Notifications.setLatestVerse(today.verse);
      if (!mounted) return;
      setState(() {
        _error = null;
        _today = today;
        _items
          ..clear()
          ..addAll(first);
        _page = 1;
        _end = first.isEmpty;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _end) return;
    setState(() => _loadingMore = true);
    try {
      final more = await fetchList(_page + 1);
      _page++;
      _end = more.isEmpty;
      _items.addAll(more);
    } catch (_) {
      _end = true;
    }
    if (mounted) setState(() => _loadingMore = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    Widget body;
    if (_today == null && _error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 48),
            const SizedBox(height: 8),
            const Text('Không tải được Lời Chúa. Kiểm tra kết nối mạng.'),
            TextButton(onPressed: _refresh, child: const Text('Thử lại')),
          ],
        ),
      );
    } else if (_today == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final today = _today!;
      final rest = _items.where((i) => i.url != today.url).toList();
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 400) _loadMore();
            return false;
          },
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: rest.length + 2,
            itemBuilder: (context, i) {
              if (i == 0) return _TodayCard(article: today);
              if (i == rest.length + 1) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: _loadingMore
                        ? const CircularProgressIndicator()
                        : const SizedBox.shrink(),
                  ),
                );
              }
              final it = rest[i - 1];
              return ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(it.title, style: theme.textTheme.bodyMedium),
                onTap: () => openReader(context, it.url),
              );
            },
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Lời Chúa hằng ngày')),
      body: body,
    );
  }
}

void openReader(BuildContext context, String url) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => LoiChuaReader(url: url)));

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.article});

  final LoiChuaArticle article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      color: scheme.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openReader(context, article.url),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HÔM NAY${article.date == null ? '' : ' · ${_fmtDate(article.date!)}'}',
                style: theme.textTheme.labelMedium?.copyWith(
                  letterSpacing: 1,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                article.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              if (article.verse.isNotEmpty) ...[
                const SizedBox(height: 14),
                VerseBox(verse: article.verse),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Đọc toàn bài →',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Câu Lời Chúa nổi bật — dòng cuối dạng "(Lc 15,10)" in nhỏ bên dưới.
class VerseBox extends StatelessWidget {
  const VerseBox({super.key, required this.verse, this.scale = 1});

  final String verse;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = verse.split('\n');
    final ref = lines.length > 1 && lines.last.startsWith('(')
        ? lines.removeLast()
        : null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: scheme.primary, width: 4)),
      ),
      child: Column(
        children: [
          Text(
            lines.join('\n'),
            textAlign: TextAlign.center,
            style: GoogleFonts.notoSerif(
              fontSize: 18 * scale,
              height: 1.55,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
            ),
          ),
          if (ref != null) ...[
            const SizedBox(height: 6),
            Text(
              ref,
              style: TextStyle(
                fontSize: 14 * scale,
                color: scheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Màn đọc toàn bài, có chỉnh cỡ chữ (lưu lại cho lần sau).
class LoiChuaReader extends StatefulWidget {
  const LoiChuaReader({super.key, required this.url});

  final String url;

  @override
  State<LoiChuaReader> createState() => _LoiChuaReaderState();
}

class _LoiChuaReaderState extends State<LoiChuaReader> {
  late Future<LoiChuaArticle> _future = fetchArticle(widget.url);
  double _scale = 1;
  final _tts = FlutterTts();
  bool _speaking = false;
  int _run = 0; // tăng mỗi lần dừng để huỷ vòng đọc đang chạy
  // Chế độ đọc: các đoạn, đoạn đang đọc và vị trí từ đang đọc trong đoạn.
  List<String> _parts = const [];
  List<GlobalKey> _keys = const [];
  int _cur = -1, _ws = 0, _we = 0;
  PiperReader? _piper;

  @override
  void dispose() {
    _run++;
    _tts.stop();
    _piper?.stop();
    super.dispose();
  }

  /// Đọc to bài viết bằng giọng tiếng Việt của máy, chia nhỏ theo đoạn
  /// (Android giới hạn ~4000 ký tự mỗi lần đọc).
  Future<void> _toggleSpeak(LoiChuaArticle a) async {
    if (_speaking) {
      _run++;
      await _tts.stop();
      await _piper?.stop();
      _piper = null;
      setState(() {
        _speaking = false;
        _cur = -1;
      });
      return;
    }
    final parts = [
      a.title,
      if (a.verse.isNotEmpty) a.verse.replaceAll('\n', ' '),
      ...speechParagraphs(a.bodyHtml),
    ];
    final prefs = await SharedPreferences.getInstance();
    final voice = piperVoiceById(prefs.getString('tts:engine'));
    if (voice != null && await isDownloaded(voice)) {
      return _speakPiper(voice, parts, prefs.getDouble('tts:rate') ?? 0.45);
    }
    final ok = await _tts.isLanguageAvailable('vi-VN');
    if (ok != true) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Máy chưa có giọng đọc tiếng Việt. Vào Cài đặt → Chuyển văn bản '
            'thành giọng nói để tải giọng Tiếng Việt.',
          ),
        ),
      );
      return;
    }
    await _tts.setLanguage('vi-VN');
    await applyVoiceSettings(_tts);
    await _tts.awaitSpeakCompletion(true);
    final run = ++_run;
    _tts.setProgressHandler((text, start, end, word) {
      if (mounted && run == _run) {
        setState(() {
          _ws = start;
          _we = end;
        });
      }
    });
    setState(() {
      _speaking = true;
      _parts = parts;
      _keys = [for (final _ in parts) GlobalKey()];
    });
    for (var i = 0; i < parts.length; i++) {
      if (run != _run || !mounted) return;
      _showPart(i);
      await _tts.speak(parts[i]);
    }
    if (run == _run && mounted) {
      setState(() {
        _speaking = false;
        _cur = -1;
      });
    }
  }

  /// Tô sáng đoạn [i] và cuộn tới nó.
  void _showPart(int i) {
    setState(() {
      _cur = i;
      _ws = _we = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[i].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.3,
          duration: const Duration(milliseconds: 300),
        );
      }
    });
  }

  /// Đọc bằng giọng Piper offline: chỉ tô theo đoạn (không có vị trí từng từ).
  Future<void> _speakPiper(
    PiperVoice voice,
    List<String> parts,
    double rate,
  ) async {
    final run = ++_run;
    setState(() {
      _speaking = true;
      _parts = parts;
      _keys = [for (final _ in parts) GlobalKey()];
      _cur = 0;
    });
    try {
      final reader = _piper = PiperReader(await engineFor(voice));
      if (run != _run) return;
      await reader.readAll(
        [
          for (var i = 0; i < parts.length; i++)
            for (final s in sentences(parts[i])) (i, s),
        ],
        speed: (rate / 0.45).clamp(0.5, 1.8),
        onPart: (i) {
          if (run == _run && mounted && i != _cur) _showPart(i);
        },
      );
    } catch (e) {
      if (mounted && run == _run) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Lỗi giọng đọc: $e')));
      }
    }
    if (run == _run && mounted) {
      setState(() {
        _speaking = false;
        _cur = -1;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final s = p.getDouble('lc:scale');
      if (s != null && mounted) setState(() => _scale = s);
    });
  }

  void _zoom(double d) {
    setState(() => _scale = (_scale + d).clamp(0.8, 1.8));
    SharedPreferences.getInstance().then(
      (p) => p.setDouble('lc:scale', _scale),
    );
  }

  /// Bài dạng các đoạn thuần, tô đoạn + từ đang đọc.
  Widget _readingView(ThemeData theme) {
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final base = GoogleFonts.notoSerif(
      fontSize: 17 * _scale,
      height: 1.6,
      color: dark ? const Color(0xFFEDE7E3) : scheme.onSurface,
    );
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 80),
      itemCount: _parts.length,
      itemBuilder: (context, i) {
        final t = _parts[i];
        final active = i == _cur;
        final style = i == 0
            ? base.copyWith(fontSize: 22 * _scale, fontWeight: FontWeight.bold)
            : base;
        final ws = _ws.clamp(0, t.length), we = _we.clamp(ws, t.length);
        return AnimatedContainer(
          key: _keys[i],
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? scheme.primaryContainer.withValues(alpha: 0.6)
                : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text.rich(
            TextSpan(
              style: active
                  ? style
                  : style.copyWith(color: style.color?.withValues(alpha: 0.55)),
              children: active && we > ws
                  ? [
                      TextSpan(text: t.substring(0, ws)),
                      TextSpan(
                        text: t.substring(ws, we),
                        style: TextStyle(
                          backgroundColor: scheme.primary,
                          color: scheme.onPrimary,
                        ),
                      ),
                      TextSpan(text: t.substring(we)),
                    ]
                  : [TextSpan(text: t)],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Scaffold(
      bottomNavigationBar: const BannerAdView(),
      appBar: AppBar(
        title: const Text('Lời Chúa'),
        actions: [
          FutureBuilder<LoiChuaArticle>(
            future: _future,
            builder: (_, snap) => IconButton(
              tooltip: _speaking ? 'Dừng đọc' : 'Đọc to',
              icon: Icon(
                _speaking ? Icons.stop_circle_outlined : Icons.volume_up,
              ),
              onPressed: snap.hasData ? () => _toggleSpeak(snap.data!) : null,
            ),
          ),
          IconButton(
            tooltip: 'Chữ nhỏ',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => _zoom(-0.1),
          ),
          IconButton(
            tooltip: 'Chữ lớn',
            icon: const Icon(Icons.text_increase),
            onPressed: () => _zoom(0.1),
          ),
          IconButton(
            tooltip: 'Mở trên web',
            icon: const Icon(Icons.open_in_browser),
            onPressed: () => launchUrl(
              Uri.parse(widget.url),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
      body: FutureBuilder<LoiChuaArticle>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Không tải được bài viết'),
                  TextButton(
                    onPressed: () => setState(
                      () => _future = fetchArticle(widget.url, refresh: true),
                    ),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final a = snap.data!;
          if (_speaking && _parts.isNotEmpty) return _readingView(theme);
          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                if (a.date != null)
                  Text(
                    _fmtDate(a.date!),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  a.title,
                  style: GoogleFonts.notoSerif(
                    fontSize: 22 * _scale,
                    height: 1.35,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (a.verse.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  VerseBox(verse: a.verse, scale: _scale),
                ],
                const SizedBox(height: 18),
                HtmlWidget(
                  a.bodyHtml,
                  textStyle: GoogleFonts.notoSerif(
                    fontSize: 17 * _scale,
                    height: 1.6,
                    color: dark
                        ? const Color(0xFFEDE7E3)
                        : theme.colorScheme.onSurface,
                  ),
                  customStylesBuilder: (el) {
                    final css = <String, String>{};
                    if (el.localName == 'p') css['margin'] = '0 0 12px 0';
                    // Chữ nghiêng của web quá nhiều -> cho đứng thẳng.
                    if (el.localName == 'em' ||
                        el.localName == 'i' ||
                        (el.attributes['style'] ?? '').contains('italic')) {
                      css['font-style'] = 'normal';
                    }
                    // Web chỉ còn giữ màu đỏ nhấn mạnh; làm sáng nó ở theme tối.
                    if (dark && (el.attributes['style'] ?? '').contains(kRed)) {
                      css['color'] = '#FF8A80';
                    }
                    return css.isEmpty ? null : css;
                  },
                ),
                const SizedBox(height: 16),
                Text(
                  'Nguồn: tgpsaigon.net',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Tách thân bài thành các đoạn văn thuần để đọc to.
List<String> speechParagraphs(String bodyHtml) {
  final doc = parseFragment(bodyHtml);
  final out = <String>[];
  for (final p in doc.querySelectorAll('p, h1, h2, h3, h4')) {
    final t = p.text
        .replaceAll('\u00a0', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (t.isEmpty) continue;
    // Chia tiếp đoạn quá dài theo câu.
    if (t.length <= 3000) {
      out.add(t);
    } else {
      out.addAll(
        RegExp(r'[^.!?]+[.!?]*').allMatches(t).map((m) => m[0]!.trim()),
      );
    }
  }
  return out;
}

/// Áp dụng giọng + tốc độ đã lưu.
Future<void> applyVoiceSettings(FlutterTts tts) async {
  final prefs = await SharedPreferences.getInstance();
  final name = prefs.getString('tts:voice');
  final locale = prefs.getString('tts:locale');
  if (name != null && locale != null) {
    await tts.setVoice({'name': name, 'locale': locale});
  }
  await tts.setSpeechRate(prefs.getDouble('tts:rate') ?? 0.45);
  await tts.setPitch(prefs.getDouble('tts:pitch') ?? 1.0);
}
