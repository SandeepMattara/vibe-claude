// Tarot online — clone trang locdaunam.com/tarot.
// Nguồn: chunk `1n99zqto35vyj.js` (component trang: câu chữ, 3 vị trí, xác suất
// đảo ngược `Math.random() > .7`, khôi phục lần gần nhất, chèn thẻ lá dưới heading).
// Khác web: không gọi worker — rút bài trên máy và luận giải ghép bằng luật
// (`logic/reading_composer.dart` + `assets/tarot/reading_parts.json`).
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_config.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/tarot_models.dart';
import 'data/tarot_repository.dart';
import 'logic/reading_composer.dart';
import 'logic/tarot_logic.dart';
import 'widgets/reading_view.dart';
import 'widgets/tarot_card_view.dart';

enum _Tab { spread, today, library, history }

enum _Phase { ask, shuffling, revealing, reading }

class TarotScreen extends StatefulWidget {
  const TarotScreen({super.key});

  @override
  State<TarotScreen> createState() => _TarotScreenState();
}

class _TarotScreenState extends State<TarotScreen> {
  TarotRepository? _repo;
  ReadingComposer? _composer;
  Object? _loadError;

  final _question = TextEditingController();
  final _focus = FocusNode();
  final _rng = Random();
  _Tab _tab = _Tab.spread;
  _Phase _phase = _Phase.ask;
  String? _topicId;
  String _error = '';
  List<DrawnCard> _drawn = [];
  int _revealed = 0;
  TarotReading? _reading;
  List<TarotReading> _history = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = await TarotRepository.load();
      final last = await repo.loadLast();
      final history = await repo.loadHistory();
      if (!mounted) return;
      setState(() {
        _repo = repo;
        _composer = ReadingComposer(repo.parts);
        _history = history;
        if (last != null) {
          _question.text = last.question;
          _reading = last;
          _drawn = last.cards;
          _revealed = 3;
          _phase = _Phase.reading;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _question.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---- Luồng trải bài -------------------------------------------------------

  void _draw() {
    if (_phase == _Phase.shuffling || _phase == _Phase.revealing) return;
    final q = _question.text.trim();
    if (q.isEmpty) {
      setState(() => _error = 'Hãy viết một câu hỏi trước khi rút bài.');
      return;
    }
    FocusScope.of(context).unfocus();
    final drawn = TarotLogic.assign(TarotLogic.localDraw(_repo!.deck, _rng), _rng);
    setState(() {
      _error = '';
      _drawn = drawn;
      _revealed = 0;
      _reading = null;
      _phase = _Phase.shuffling;
    });
    // Xào bài ~1.4s rồi lật lần lượt từng lá, cuối cùng ghép luận giải.
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _phase = _Phase.revealing);
      var i = 0;
      _timer = Timer.periodic(const Duration(milliseconds: 550), (t) {
        if (!mounted) return t.cancel();
        i++;
        if (i <= 3) {
          setState(() => _revealed = i);
        } else {
          t.cancel();
          _finish(q, drawn);
        }
      });
    });
  }

  void _finish(String q, List<DrawnCard> drawn) {
    final text = _composer!.compose(question: q, topicId: _topicId, cards: drawn);
    final r = TarotReading(question: q, cards: drawn, timestamp: DateTime.now().millisecondsSinceEpoch, result: text);
    _repo!.save(r);
    setState(() {
      _reading = r;
      _phase = _Phase.reading;
      _history = [r, ..._history].take(TarotRepository.historyLimit).toList();
    });
  }

  void _reset() {
    _timer?.cancel();
    _repo?.clearLast();
    setState(() {
      _drawn = [];
      _reading = null;
      _revealed = 0;
      _question.clear();
      _phase = _Phase.ask;
    });
  }

  void _openFromHistory(TarotReading r) {
    setState(() {
      _tab = _Tab.spread;
      _question.text = r.question;
      _drawn = r.cards;
      _reading = r;
      _revealed = 3;
      _phase = _Phase.reading;
    });
  }

  Future<void> _share(BuildContext ctx, TarotReading r) async {
    final box = ctx.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      text: TarotLogic.shareText(r, siteUrl: ApiConfig.siteUrl),
      subject: 'Trải bài Tarot ba lá',
      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  // ---- Giao diện ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return AppPage(title: 'Tarot online', children: [
        ErrorRetry(message: 'Không đọc được dữ liệu bộ bài.', onRetry: () {
          setState(() => _loadError = null);
          _load();
        }),
      ]);
    }
    if (_repo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tarot online')),
        body: Center(child: CircularProgressIndicator(color: AppColors.primaryDeep)),
      );
    }
    return AppPage(
      title: 'Tarot online',
      children: [
        _hero(),
        const SizedBox(height: 18),
        _tabs(),
        const SizedBox(height: 18),
        switch (_tab) {
          _Tab.spread => _spreadTab(),
          _Tab.today => _todayTab(),
          _Tab.library => _LibraryTab(deck: _repo!.deck, composer: _composer!),
          _Tab.history => _historyTab(),
        },
        const SizedBox(height: 20),
        const Center(
          child: Text(
            'Luận giải được ghép trên máy từ ý nghĩa lá bài, để giải trí và suy ngẫm. Bạn luôn là người quyết định hành trình của mình.',
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 28),
        _article(_repo!.article),
      ],
    );
  }

  Widget _hero() {
    final big = Responsive.isTablet(context);
    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('THƯ PHÒNG CHIÊM NGHIỆM · LỘC ĐẦU NĂM', style: AppText.eyebrow.copyWith(color: AppColors.onPrimary)),
      const SizedBox(height: 10),
      Text('Mở một lá bài.', style: AppText.serif(size: big ? 38 : 30, color: AppColors.onPrimary)),
      Text('Lắng một lời lòng.',
          style: AppText.serif(size: big ? 38 : 30, color: AppColors.onPrimary, style: FontStyle.italic, weight: FontWeight.w500)),
      const SizedBox(height: 10),
      Text(
        'Giữa những điều chưa tỏ, dành cho mình một khoảng lặng. Trải ba lá Tarot và tìm một góc nhìn mới cho câu hỏi của bạn.',
        style: AppText.sans(color: AppColors.onPrimary),
      ),
    ]);
    final art = Column(children: [
      SizedBox(
        height: big ? 170 : 120,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final a in [-.12, 0.0, .12])
            Transform.rotate(angle: a, child: const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: TarotBack())),
        ]),
      ),
      const SizedBox(height: 8),
      Text('QUÁ KHỨ · HIỆN TẠI · TƯƠNG LAI', style: AppText.eyebrow.copyWith(color: AppColors.onPrimary, fontSize: 10)),
    ]);
    return Container(
      padding: EdgeInsets.all(big ? 28 : 20),
      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(20)),
      child: big
          ? Row(children: [Expanded(flex: 3, child: copy), const SizedBox(width: 20), Expanded(flex: 2, child: art)])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [copy, const SizedBox(height: 18), art]),
    );
  }

  Widget _tabs() {
    const labels = {
      _Tab.spread: ('Trải bài ba lá', Icons.style_outlined),
      _Tab.today: ('Lá bài hôm nay', Icons.wb_sunny_outlined),
      _Tab.library: ('Thư viện lá bài', Icons.grid_view_rounded),
      _Tab.history: ('Lịch sử', Icons.history),
    };
    final busy = _phase == _Phase.shuffling || _phase == _Phase.revealing;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final e in labels.entries)
        ChoiceChip(
          selected: _tab == e.key,
          onSelected: busy ? null : (_) => setState(() => _tab = e.key),
          avatar: Icon(e.value.$2, size: 18, color: AppColors.onPrimary),
          label: Text(e.value.$1),
          labelStyle: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.onPrimary),
          selectedColor: AppColors.primary,
          backgroundColor: AppColors.surface,
          side: BorderSide(color: AppColors.lineStrong),
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
    ]);
  }

  Widget _steps() {
    Widget step(String t, bool on) => Text(t,
        style: AppText.caption.copyWith(color: on ? AppColors.primaryDark : AppColors.inkMuted, fontWeight: on ? FontWeight.w700 : null));
    final i = switch (_phase) { _Phase.ask => 0, _Phase.shuffling || _Phase.revealing => 1, _Phase.reading => 2 };
    return Wrap(alignment: WrapAlignment.center, spacing: 10, children: [
      step('01 · Đặt câu hỏi', i == 0),
      step('—', false),
      step('02 · Rút ba lá', i == 1),
      step('—', false),
      step('03 · Chiêm nghiệm', i == 2),
    ]);
  }

  Widget _spreadTab() {
    final children = <Widget>[_steps(), const SizedBox(height: 14)];
    if (_error.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(_error, textAlign: TextAlign.center, style: AppText.sans(color: AppColors.bad, weight: FontWeight.w700)),
      ));
    }
    if (_phase == _Phase.ask) {
      children.add(ContentFrame.reading(padding: EdgeInsets.zero, child: _askCard()));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    }

    final spread = _spreadBoard();
    final reading = _readingCard();
    if (Responsive.isWide(context)) {
      children.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 5, child: spread),
        const SizedBox(width: 24),
        Expanded(flex: 6, child: reading),
      ]));
    } else {
      children.add(ContentFrame.reading(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [spread, const SizedBox(height: 20), reading]),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _askCard() {
    final topics = _composer!.topics.where((t) => t['id'] != 'general').toList();
    return AppCard(
      padding: const EdgeInsets.all(22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Đặt Câu Hỏi Của Bạn', textAlign: TextAlign.center, style: AppText.h2),
        const SizedBox(height: 6),
        Text('Tập trung tâm trí vào điều bạn đang trăn trở: công việc, tình cảm hay dự định sắp tới.',
            textAlign: TextAlign.center, style: AppText.caption),
        const SizedBox(height: 16),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final t in topics)
            ChoiceChip(
              label: Text(t['label'] as String),
              selected: _topicId == t['id'],
              onSelected: (on) => setState(() => _topicId = on ? t['id'] as String : null),
              selectedColor: AppColors.primaryBright,
              backgroundColor: AppColors.surfaceWarm,
              side: BorderSide(color: AppColors.line),
              labelStyle: AppText.sans(size: 13.5, weight: FontWeight.w600, color: AppColors.onPrimary),
              showCheckmark: false,
            ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(color: AppColors.surfaceWarm, borderRadius: BorderRadius.circular(14)),
          child: TextField(
            controller: _question,
            focusNode: _focus,
            maxLength: 1000,
            minLines: 3,
            maxLines: 6,
            onChanged: (_) => setState(() {}),
            style: AppText.serif(size: 16, weight: FontWeight.w400, height: 1.5),
            decoration: InputDecoration(
              border: InputBorder.none,
              counterText: '',
              hintText:
                  'Ví dụ: Công việc sắp tới của tôi có khởi sắc không? Hoặc: Tình cảm của tôi trong năm mới có chuyển biến gì?',
              hintStyle: AppText.serif(size: 16, weight: FontWeight.w400, color: AppColors.inkMuted, height: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Rút 3 lá bài & Xem giải mã',
          icon: Icons.auto_awesome,
          expand: true,
          onPressed: _question.text.trim().isEmpty ? null : _draw,
        ),
      ]),
    );
  }

  Widget _spreadBoard() {
    if (_phase == _Phase.shuffling) {
      return const SizedBox(height: 260, child: _ShuffleAnimation());
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_question.text.trim().isNotEmpty) ...[
        Text('“${_question.text.trim()}”', textAlign: TextAlign.center,
            style: AppText.serif(size: 16, weight: FontWeight.w500, style: FontStyle.italic, color: AppColors.inkSoft)),
        const SizedBox(height: 14),
      ],
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < _drawn.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _slot(_drawn[i], i < _revealed)),
        ],
      ]),
    ]);
  }

  Widget _slot(DrawnCard d, bool open) {
    return Column(children: [
      Text(d.position.toUpperCase(), style: AppText.eyebrow.copyWith(fontSize: 11)),
      const SizedBox(height: 8),
      GestureDetector(
        onTap: open ? () => _showCard(d.card, d.isReversed) : null,
        child: FlipTarotCard(drawn: d, revealed: open),
      ),
      const SizedBox(height: 8),
      AnimatedOpacity(
        opacity: open ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: Column(children: [
          Text(d.card.name, textAlign: TextAlign.center, style: AppText.serif(size: 14, height: 1.2)),
          Text(d.orientation, style: AppText.caption.copyWith(fontSize: 11.5)),
        ]),
      ),
    ]);
  }

  Widget _readingCard() {
    final r = _reading;
    return AppCard(
      padding: const EdgeInsets.all(22),
      child: r == null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(children: [
                CircularProgressIndicator(color: AppColors.primaryDeep),
                const SizedBox(height: 14),
                Text('Đang phân tích liên kết giữa các lá bài...',
                    style: AppText.serif(size: 14, weight: FontWeight.w400, style: FontStyle.italic, color: AppColors.inkMuted)),
              ]),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ReadingView(markdown: r.result!, cards: r.cards),
              Divider(height: 32, color: AppColors.line),
              Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                GhostButton(label: 'Thực hiện trải bài mới', icon: Icons.refresh, onPressed: _reset),
                Builder(builder: (c) => GhostButton(label: 'Chia sẻ', icon: Icons.ios_share, onPressed: () => _share(c, r))),
              ]),
            ]),
    );
  }

  Widget _todayTab() {
    final today = DateTime.now();
    final d = TarotLogic.cardOfDay(_repo!.deck, today);
    final kw = _composer!.keywords(d.card, d.isReversed);
    final card = SizedBox(width: 200, child: TarotFace(card: d.card, reversed: d.isReversed));
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Eyebrow('Lá bài hôm nay · ${today.day}/${today.month}/${today.year}'),
      const SizedBox(height: 8),
      Text(d.card.name, style: AppText.h1),
      Text(d.orientation, style: AppText.caption),
      const SizedBox(height: 12),
      Text('Thông điệp: $kw.', style: AppText.bodyStrong),
      const SizedBox(height: 10),
      Text(TarotLogic.displayText(d.meaning), style: AppText.body),
      const SizedBox(height: 14),
      GhostButton(label: 'Xem chi tiết lá bài', icon: Icons.menu_book_outlined, onPressed: () => _showCard(d.card, d.isReversed)),
    ]);
    return ContentFrame(
      maxWidth: 860,
      padding: EdgeInsets.zero,
      child: AppCard(
        padding: const EdgeInsets.all(22),
        child: Responsive.isTablet(context)
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [card, const SizedBox(width: 24), Expanded(child: text)])
            : Column(children: [card, const SizedBox(height: 18), text]),
      ),
    );
  }

  Widget _historyTab() {
    if (_history.isEmpty) {
      return const DisclaimerNote('Chưa có lần trải bài nào. Các lần trải bài gần đây sẽ được lưu trên máy này.');
    }
    return ContentFrame.reading(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in _history) ...[
          AppCard(
            onTap: () => _openFromHistory(r),
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              for (final d in r.cards)
                Padding(padding: const EdgeInsets.only(right: 6), child: SizedBox(width: 34, child: TarotFace(card: d.card, reversed: d.isReversed))),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.question, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.bodyStrong),
                  Text(_fmt(r.timestamp), style: AppText.caption),
                ]),
              ),
              Icon(Icons.chevron_right, color: AppColors.inkMuted),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        Center(
          child: TextButton.icon(
            onPressed: () async {
              await _repo!.clearHistory();
              setState(() => _history = []);
            },
            icon: Icon(Icons.delete_outline, color: AppColors.inkSoft),
            label: Text('Xoá lịch sử', style: AppText.sans(color: AppColors.inkSoft)),
          ),
        ),
      ]),
    );
  }

  static String _fmt(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.hour)}:${two(d.minute)} · ${d.day}/${d.month}/${d.year}';
  }

  Widget _article(TarotArticle a) {
    return ContentFrame.reading(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Divider(color: AppColors.line),
        const SizedBox(height: 14),
        Text(a.title, style: AppText.h2),
        const SizedBox(height: 4),
        Text(a.subtitle, style: AppText.caption),
        const SizedBox(height: 12),
        for (final b in a.blocks)
          switch (b['type']) {
            'h3' => Padding(padding: const EdgeInsets.only(top: 8, bottom: 6), child: Text(b['text'] as String, style: AppText.h3)),
            'li' => Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 8),
                child: Text.rich(TextSpan(style: AppText.body, children: [
                  const TextSpan(text: '•  '),
                  TextSpan(text: b['strong'] as String? ?? '', style: AppText.bodyStrong),
                  TextSpan(text: ' ${b['text']}'),
                ])),
              ),
            _ => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(b['text'] as String, style: AppText.body)),
          },
      ]),
    );
  }

  void _showCard(TarotCard c, bool reversed) => showTarotCardSheet(context, c, _composer!, reversed: reversed);
}

/// Bảng chi tiết một lá bài (dùng cho thư viện, lá hôm nay, chạm vào lá đã lật).
void showTarotCardSheet(BuildContext context, TarotCard c, ReadingComposer composer, {bool reversed = false}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.bg,
    constraints: const BoxConstraints(maxWidth: Responsive.readingWidth),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .85,
      maxChildSize: .95,
      builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(22, 18, 22, 32), children: [
        Center(child: SizedBox(width: 170, child: TarotFace(card: c, reversed: reversed))),
        const SizedBox(height: 16),
        Text(c.name, textAlign: TextAlign.center, style: AppText.h1),
        Text(
          [c.isMajor ? 'Ẩn Chính (Major Arcana)' : 'Ẩn Phụ (Minor Arcana)', if (c.suitLabel != null) c.suitLabel!].join(' · '),
          textAlign: TextAlign.center,
          style: AppText.caption,
        ),
        const SizedBox(height: 16),
        _meaning('Chiều xuôi', composer.keywords(c, false), c.meaningUp),
        _meaning('Đảo ngược', composer.keywords(c, true), c.meaningRev),
        if ((c.desc ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Mô tả hình ảnh', style: AppText.h3),
          const SizedBox(height: 6),
          Text(TarotLogic.displayText(c.desc), style: AppText.body),
        ],
      ]),
    ),
  );
}

Widget _meaning(String title, String kw, String raw) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        color: AppColors.surfaceWarm,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title.toUpperCase(), style: AppText.eyebrow),
          const SizedBox(height: 6),
          Text(kw, style: AppText.bodyStrong),
          const SizedBox(height: 6),
          Text(TarotLogic.displayText(raw), style: AppText.caption.copyWith(color: AppColors.inkSoft)),
        ]),
      ),
    );

/// Hoạt ảnh xào bài: các lá mặt sau trượt qua lại và xoay nhẹ.
class _ShuffleAnimation extends StatefulWidget {
  const _ShuffleAnimation();

  @override
  State<_ShuffleAnimation> createState() => _ShuffleAnimationState();
}

class _ShuffleAnimationState extends State<_ShuffleAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Expanded(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => LayoutBuilder(builder: (context, box) {
            final w = min(box.maxHeight * tarotCardAspect, 130.0);
            return Stack(alignment: Alignment.center, children: [
              for (var i = 0; i < 7; i++)
                Transform.translate(
                  offset: Offset((i - 3) * 18.0 * Curves.easeInOut.transform(_c.value) * (i.isEven ? 1 : -1), 0),
                  child: Transform.rotate(
                    angle: (i - 3) * .06 * (1 - _c.value),
                    child: SizedBox(width: w, child: const TarotBack()),
                  ),
                ),
            ]);
          }),
        ),
      ),
      const SizedBox(height: 10),
      Text('Đang xào bài...', style: AppText.serif(size: 14, weight: FontWeight.w400, style: FontStyle.italic, color: AppColors.inkMuted)),
    ]);
  }
}

/// Thư viện 78 lá: lọc theo nhóm, chạm để xem chi tiết.
class _LibraryTab extends StatefulWidget {
  const _LibraryTab({required this.deck, required this.composer});

  final List<TarotCard> deck;
  final ReadingComposer composer;

  @override
  State<_LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<_LibraryTab> {
  String _filter = 'all';

  static const _filters = {
    'all': 'Tất cả',
    'major': 'Ẩn Chính',
    'cups': 'Cốc',
    'wands': 'Gậy',
    'swords': 'Kiếm',
    'pentacles': 'Tiền',
  };

  @override
  Widget build(BuildContext context) {
    final cards = widget.deck.where((c) => switch (_filter) {
          'all' => true,
          'major' => c.isMajor,
          _ => c.suit == _filter,
        }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in _filters.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: _filter == e.key,
            onSelected: (_) => setState(() => _filter = e.key),
            selectedColor: AppColors.primaryBright,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: AppColors.line),
            labelStyle: AppText.sans(size: 13.5, weight: FontWeight.w600, color: AppColors.onPrimary),
            showCheckmark: false,
          ),
      ]),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (context, box) {
        final cols = (box.maxWidth / 120).floor().clamp(3, 8);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 14,
            childAspectRatio: .48,
          ),
          itemBuilder: (context, i) {
            final c = cards[i];
            return InkWell(
              onTap: () => showTarotCardSheet(context, c, widget.composer),
              child: Column(children: [
                TarotFace(card: c),
                const SizedBox(height: 6),
                Text(c.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                    style: AppText.sans(size: 12, weight: FontWeight.w700, height: 1.25)),
              ]),
            );
          },
        );
      }),
    ]);
  }
}
