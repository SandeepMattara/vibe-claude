// Màn "Cờ Caro Đầu Xuân" — clone trang /tro-choi-dan-gian/caro
// (chunk gốc `2en70_7q41sr8.js`, module 97323). Luật + AI ở `logic/caro_logic.dart`.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/games_content.dart';
import 'logic/caro_logic.dart';
import 'widgets/caro_board.dart';
import 'widgets/confetti.dart';

enum _Mode { pve, pvp, online }

class CaroScreen extends StatefulWidget {
  const CaroScreen({super.key});

  @override
  State<CaroScreen> createState() => _CaroScreenState();
}

class _CaroScreenState extends State<CaroScreen> {
  // Câu chữ lấy nguyên từ chunk gốc.
  static const _onlineUnavailable =
      'Chơi online hiện chưa sẵn sàng. Bạn vẫn có thể chơi với máy hoặc trên cùng thiết bị.';

  /// Người chơi luôn cầm X và đi trước (web chỉ đổi phe ở chế độ online).
  static const _playerSide = 'X';

  final _confetti = ConfettiController();
  final _rnd = Random();

  GamePageText _text = const GamePageText();
  CaroBoard _board = caroEmptyBoard();
  String _turn = 'X';
  String? _winner;
  List<(int, int)> _winLine = const [];
  (int, int)? _lastMove;
  _Mode _mode = _Mode.pve;
  bool _aiThinking = false;
  bool _showWinDialog = false;
  final Map<String, int> _score = {'X': 0, 'O': 0};

  /// Tăng mỗi lần sang ván mới để nước máy đang chờ (400ms) của ván cũ bị bỏ.
  int _gameId = 0;
  Timer? _confettiTimer;

  @override
  void initState() {
    super.initState();
    GamesContent.load().then((c) {
      if (mounted) setState(() => _text = c.caro);
    });
  }

  @override
  void dispose() {
    _gameId++;
    _confettiTimer?.cancel();
    _confetti.dispose();
    super.dispose();
  }

  // JS `ex()`: dọn bàn, X đi trước.
  void _resetBoard() {
    _gameId++;
    _confettiTimer?.cancel();
    _confetti.clear();
    setState(() {
      _board = caroEmptyBoard();
      _winner = null;
      _winLine = const [];
      _turn = 'X';
      _lastMove = null;
      _aiThinking = false;
      _showWinDialog = false;
    });
  }

  // JS `eb(mode)`: đổi chế độ thì xoá cả tỉ số.
  void _setMode(_Mode mode) {
    _mode = mode;
    _score['X'] = 0;
    _score['O'] = 0;
    _resetBoard();
  }

  void _onCellTap(int r, int c) {
    if (_board[r][c] != null || _winner != null || _aiThinking) return;
    if (_mode == _Mode.pve && _turn != _playerSide) return;
    // Online chưa vào phòng được nên không nhận nước đi (như web khi chưa "joined").
    if (_mode == _Mode.online) return;
    _place(r, c, _turn);
    if (_winner == null && _mode == _Mode.pve) _scheduleAi();
  }

  void _place(int r, int c, String player) {
    final next = caroCopyBoard(_board)..[r][c] = player;
    final win = caroCheckWin(next, r, c, player);
    setState(() {
      _board = next;
      _lastMove = (r, c);
      if (win != null) {
        _winner = win.winner;
        _winLine = win.line;
        _score[win.winner] = _score[win.winner]! + 1;
        _showWinDialog = true;
      } else {
        _turn = caroOther(player);
      }
    });
    if (win != null) _celebrate();
  }

  // Máy đánh sau 400ms như web. AI chỉ tìm 1 lớp (~0,2ms) nên chạy thẳng trên UI thread.
  void _scheduleAi() {
    final ai = caroOther(_playerSide);
    final game = _gameId;
    setState(() => _aiThinking = true);
    Future.delayed(const Duration(milliseconds: 400), () {
      if (!mounted || game != _gameId) return;
      final (r, c) = caroBestMove(_board, ai: ai, random: _rnd);
      _aiThinking = false;
      if (_board[r][c] != null) {
        setState(() {});
        return;
      }
      _place(r, c, ai);
    });
  }

  // Pháo giấy 3 giây, mỗi 250ms bắn hai chùm thưa dần (đúng tham số của web).
  void _celebrate() {
    _confettiTimer?.cancel();
    final end = DateTime.now().add(const Duration(seconds: 3));
    _confettiTimer = Timer.periodic(const Duration(milliseconds: 250), (t) {
      final left = end.difference(DateTime.now()).inMilliseconds;
      if (left <= 0) {
        t.cancel();
        return;
      }
      final count = left / 3000 * 40;
      double between(double a, double b) => _rnd.nextDouble() * (b - a) + a;
      for (final x in [between(.2, .4), between(.6, .8)]) {
        _confetti.fire(
          particleCount: count,
          startVelocity: 30,
          spread: 360,
          ticks: 60,
          origin: Offset(x, _rnd.nextDouble() - .2),
        );
      }
    });
  }

  String _name(String side) => switch (_mode) {
        _Mode.pve => side == _playerSide ? 'Bạn' : 'Máy',
        _Mode.online => side == _playerSide ? 'Bạn' : 'Đối thủ',
        _Mode.pvp => side == 'X' ? 'Người chơi 1' : 'Người chơi 2',
      };

  @override
  Widget build(BuildContext context) {
    final wide = Responsive.isWide(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cờ Caro')),
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            Positioned.fill(child: wide ? _wideLayout() : _narrowLayout()),
            if (_winner != null && _showWinDialog) Positioned.fill(child: _winOverlay()),
            Positioned.fill(child: ConfettiLayer(controller: _confetti)),
          ],
        ),
      ),
    );
  }

  // iPad ngang: bàn cờ bên trái, bảng điều khiển bên phải.
  Widget _wideLayout() {
    final gutter = Responsive.gutter(context);
    return Padding(
      padding: EdgeInsets.all(gutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Center(child: _boardFrame())),
          SizedBox(width: gutter),
          SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _intro(),
                  const SizedBox(height: 20),
                  _modeSwitch(),
                  const SizedBox(height: 14),
                  _scoreCard(),
                  if (_mode == _Mode.online) ...[const SizedBox(height: 14), _onlineCard()],
                  const SizedBox(height: 14),
                  _newGameButton(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _narrowLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 16, bottom: 40),
      child: ContentFrame(
        maxWidth: 680,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(),
            const SizedBox(height: 18),
            _modeSwitch(),
            const SizedBox(height: 14),
            if (_mode == _Mode.online) ...[_onlineCard(), const SizedBox(height: 14)],
            _scoreCard(),
            const SizedBox(height: 14),
            _boardFrame(),
            const SizedBox(height: 14),
            Center(child: _newGameButton()),
          ],
        ),
      ),
    );
  }

  Widget _intro() => PageIntro(
        eyebrow: _text.eyebrow.isEmpty ? 'Khai Xuân Đấu Trí' : _text.eyebrow,
        title: _text.title.isEmpty ? 'Cờ Caro Đầu Xuân' : _text.title,
        description: _text.intro.isEmpty ? null : _text.intro,
      );

  Widget _modeSwitch() {
    Widget seg(_Mode mode, IconData icon, String label) {
      final on = _mode == mode;
      return Expanded(
        child: Material(
          color: on ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _setMode(mode),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 17, color: on ? AppColors.onPrimary : AppColors.inkSoft),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.sans(
                        size: 13.5,
                        weight: FontWeight.w700,
                        color: on ? AppColors.onPrimary : AppColors.inkSoft,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(children: [
        seg(_Mode.pve, Icons.memory, 'Vs Máy'),
        seg(_Mode.pvp, Icons.group_outlined, '2 Người'),
        seg(_Mode.online, Icons.public, 'Online'),
      ]),
    );
  }

  Widget _scoreCard() {
    Widget side(String s) {
      final active = _turn == s && _winner == null;
      final color = active ? AppColors.onPrimary : AppColors.inkMuted;
      final icon = Icon(s == 'X' ? Icons.close : Icons.circle_outlined, size: 18, color: color);
      final label = Flexible(
        child: Text(
          _name(s),
          overflow: TextOverflow.ellipsis,
          style: AppText.sans(
            size: 13,
            weight: active ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      );
      return Expanded(
        child: Align(
          alignment: s == 'X' ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: active ? AppColors.primaryBright : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: s == 'X'
                  ? [icon, const SizedBox(width: 6), label]
                  : [label, const SizedBox(width: 6), icon],
            ),
          ),
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(children: [
        side('X'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: _aiThinking
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryDeep),
                )
              : Text('${_score['X']} - ${_score['O']}', style: AppText.h3),
        ),
        side('O'),
      ]),
    );
  }

  Widget _boardFrame() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760, maxHeight: 760),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: EdgeInsets.all(Responsive.value(context, phone: 8.0, tablet: 14.0)),
          decoration: BoxDecoration(
            color: const Color(0xFFF7EFE2), // khung gỗ của bàn cờ (màu bàn chơi của web)
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: CaroBoardView(
            board: _board,
            winLine: _winLine,
            lastMove: _lastMove,
            onCellTap: _onCellTap,
          ),
        ),
      ),
    );
  }

  Widget _newGameButton() =>
      GhostButton(label: 'Ván mới', icon: Icons.refresh, onPressed: _resetBoard);

  Widget _onlineCard() {
    return AppCard(
      color: AppColors.surfaceWarm,
      child: Column(
        children: [
          Text('Vào Phòng Đấu Trực Tuyến', style: AppText.h3, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(
            'Nhập tên và mã phòng để thi đấu với bạn bè',
            style: AppText.caption,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            _onlineUnavailable,
            textAlign: TextAlign.center,
            style: AppText.sans(size: 13, weight: FontWeight.w600, color: AppColors.primaryDark),
          ),
        ],
      ),
    );
  }

  Widget _winOverlay() {
    final title = _winner == _playerSide
        ? 'Chúc Mừng Chiến Thắng!'
        : _mode == _Mode.pve
            ? 'Máy Đã Chiến Thắng'
            : 'Đối Thủ Chiến Thắng';
    return GestureDetector(
      // Chạm ra ngoài để xem lại bàn cờ và đường thắng.
      onTap: () => setState(() => _showWinDialog = false),
      child: ColoredBox(
        color: Colors.black.withValues(alpha: .4),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(28),
              constraints: const BoxConstraints(maxWidth: 380),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.emoji_events_outlined, size: 48, color: AppColors.primary),
                  const SizedBox(height: 14),
                  Text(title, style: AppText.h2, textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text(
                    'Nước cờ xuất sắc! Chúc bạn một năm mới vạn sự hanh thông, trí tuệ minh mẫn.',
                    style: AppText.body.copyWith(fontSize: 13.5),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(label: 'Chơi ván tiếp theo', onPressed: _resetBoard),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
