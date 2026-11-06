import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads.dart';
import '../models.dart';

/// Nền đọc: theo app, giấy ngà, đen (đọc đêm).
enum ReaderBg { app, paper, night }

const _bgColors = {
  ReaderBg.paper: (Color(0xFFF4ECD8), Color(0xFF3B2F25)),
  ReaderBg.night: (Color(0xFF0E0B0C), Color(0xFFB8AEA9)),
};

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.detail,
    required this.index,
    this.resume = false,
  });

  final StoryDetail detail;
  final int index;

  /// Cuộn tới vị trí đã đọc dở thay vì đầu chương.
  final bool resume;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final _scroll = ScrollController();
  late int _pos = widget.detail.chapters.indexWhere(
    (c) => c.index == widget.index,
  );
  late Future<Chapter> _future;
  double _scale = 1.0;
  ReaderBg _bg = ReaderBg.app;
  double _progress = 0;
  Timer? _saveTimer;
  Set<int> _read = {};

  /// Vị trí (0..1) đã lưu của chương này, null nếu chưa đọc dở chương này.
  double? _savedAt;

  /// Chỉ lưu tiến độ sau khi đã khôi phục vị trí, tránh ghi đè bằng 0.
  bool _ready = false;

  List<ChapterRef> get _chapters => widget.detail.chapters;
  ChapterRef get _ref => _chapters[_pos];

  @override
  void initState() {
    super.initState();
    if (_pos < 0) _pos = 0;
    _future = _load();
    _scroll.addListener(_onScroll);
    Progress.readChapters(widget.detail.story.dir).then((r) {
      if (mounted) setState(() => _read = r);
    });
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _scale = p.getDouble('scale') ?? 1.0;
        _bg = ReaderBg.values[p.getInt('bg') ?? 0];
      });
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _save();
    _scroll.dispose();
    super.dispose();
  }

  Future<Chapter> _load() async {
    _ready = false;
    final ch = await loadChapter(widget.detail.story, _ref);
    final at = await Progress.position(widget.detail.story.dir, _ref.index);
    _savedAt = at != null && at > 0.01 ? at : null;
    return ch;
  }

  /// Gọi sau frame đầu tiên của chương: nhảy tới chỗ đang đọc nếu mở từ
  /// "Đọc tiếp", rồi mới bắt đầu ghi tiến độ.
  void _afterFirstLayout() {
    if (_ready || !_scroll.hasClients) return;
    final at = _savedAt;
    if (at != null) _jumpTo(at);
    _ready = true;
    _onScroll();
  }

  void _jumpTo(double at) {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(at * _scroll.position.maxScrollExtent);
  }

  void _onScroll() {
    if (!_ready || !_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final p = max <= 0 ? 1.0 : (_scroll.offset / max).clamp(0.0, 1.0);
    if ((p - _progress).abs() > 0.005) setState(() => _progress = p);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _save);
  }

  void _save() {
    if (_ready) Progress.save(widget.detail.story.dir, _ref.index, _progress);
  }

  void _goTo(int pos) {
    if (pos < 0 || pos >= _chapters.length) return;
    _save();
    setState(() {
      _pos = pos;
      _progress = 0;
      _savedAt = null;
      _future = _load();
    });
  }

  void _setScale(double v) {
    setState(() => _scale = v.clamp(0.8, 1.8));
    SharedPreferences.getInstance().then((p) => p.setDouble('scale', _scale));
  }

  void _setBg(ReaderBg b) {
    setState(() => _bg = b);
    SharedPreferences.getInstance().then((p) => p.setInt('bg', b.index));
  }

  void _showChapters() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, sc) => ListView.builder(
          controller: sc,
          itemCount: _chapters.length,
          // Mở sheet ở gần chương đang đọc.
          itemExtent: 56,
          itemBuilder: (_, i) {
            final c = _chapters[i];
            final cur = i == _pos;
            return ListTile(
              selected: cur,
              leading: Text('${c.index}'),
              title: Text(
                c.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: cur ? FontWeight.bold : null),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _goTo(i);
              },
            );
          },
        ),
      ),
    ).ignore();
  }

  void _showSettings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Cỡ chữ'),
              Row(
                children: [
                  const Icon(Icons.text_decrease, size: 18),
                  Expanded(
                    child: Slider(
                      value: _scale,
                      min: 0.8,
                      max: 1.8,
                      divisions: 10,
                      label: '${(_scale * 100).round()}%',
                      onChanged: (v) {
                        _setScale(v);
                        setSheet(() {});
                      },
                    ),
                  ),
                  const Icon(Icons.text_increase, size: 22),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Nền đọc'),
              const SizedBox(height: 8),
              SegmentedButton<ReaderBg>(
                segments: const [
                  ButtonSegment(value: ReaderBg.app, label: Text('Mặc định')),
                  ButtonSegment(value: ReaderBg.paper, label: Text('Giấy')),
                  ButtonSegment(value: ReaderBg.night, label: Text('Đêm')),
                ],
                selected: {_bg},
                onSelectionChanged: (s) {
                  _setBg(s.first);
                  setSheet(() {});
                },
              ),
            ],
          ),
        ),
      ),
    ).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final custom = _bgColors[_bg];
    final bg = custom?.$1 ?? scheme.surface;
    final fg =
        custom?.$2 ?? (dark ? const Color(0xFFEDE7E3) : scheme.onSurface);
    final body = GoogleFonts.notoSerif(
      fontSize: 18 * _scale,
      height: 1.7,
      color: fg,
    );
    final hasPrev = _pos > 0, hasNext = _pos < _chapters.length - 1;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        title: Text(
          'Chương ${_ref.index}/${_chapters.length}',
          style: TextStyle(fontSize: 16, color: fg),
        ),
        actions: [
          IconButton(
            tooltip: _read.contains(_ref.index)
                ? 'Bỏ đánh dấu đã đọc'
                : 'Đánh dấu đã đọc',
            icon: Icon(
              _read.contains(_ref.index)
                  ? Icons.check_circle
                  : Icons.check_circle_outline,
            ),
            onPressed: () {
              final read = !_read.contains(_ref.index);
              setState(
                () => read ? _read.add(_ref.index) : _read.remove(_ref.index),
              );
              Progress.setRead(widget.detail.story.dir, _ref.index, read);
            },
          ),
          IconButton(
            tooltip: 'Mục lục',
            icon: const Icon(Icons.format_list_bulleted),
            onPressed: _showChapters,
          ),
          IconButton(
            tooltip: 'Cài đặt đọc',
            icon: const Icon(Icons.text_fields),
            onPressed: _showSettings,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 2,
            backgroundColor: Colors.transparent,
          ),
        ),
      ),
      body: FutureBuilder<Chapter>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Lỗi đọc chương: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final ch = snap.data!;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _afterFirstLayout(),
          );
          // Không dùng ListView (lazy) để chiều dài chương đo chính xác,
          // nhảy tới % đã lưu mới đúng chỗ.
          return SelectionArea(
            child: SingleChildScrollView(
              key: ValueKey(_pos),
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    ch.ref.title,
                    style: GoogleFonts.notoSerif(
                      fontSize: 23 * _scale,
                      height: 1.35,
                      fontWeight: FontWeight.bold,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${ch.ref.minutes} phút đọc',
                    style: TextStyle(color: fg.withValues(alpha: 0.5)),
                  ),
                  const SizedBox(height: 20),
                  for (final p in ch.paragraphs)
                    Padding(
                      padding: EdgeInsets.only(bottom: 14 * _scale),
                      child: Text(p, style: body),
                    ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      hasNext ? '— Hết chương —' : '— Hết truyện —',
                      style: TextStyle(color: fg.withValues(alpha: 0.5)),
                    ),
                  ),
                  if (hasNext) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(
                        'Đọc tiếp: ${_chapters[_pos + 1].title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => _goTo(_pos + 1),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton:
          _savedAt != null && _ready && _progress < _savedAt! - 0.02
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.bookmark),
              label: Text('Tới chỗ đang đọc ${(_savedAt! * 100).round()}%'),
              onPressed: () => _jumpTo(_savedAt!),
            )
          : null,
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: BoxDecoration(
                color: bg,
                border: Border(
                  top: BorderSide(color: fg.withValues(alpha: 0.12)),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Trước'),
                    onPressed: hasPrev ? () => _goTo(_pos - 1) : null,
                  ),
                  Expanded(
                    child: Text(
                      '${(_progress * 100).round()}%',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: fg.withValues(alpha: 0.6)),
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: TextButton.icon(
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Sau'),
                      onPressed: hasNext ? () => _goTo(_pos + 1) : null,
                    ),
                  ),
                ],
              ),
            ),
            const BannerAdView(safeArea: false),
          ],
        ),
      ),
    );
  }
}
