// Màn "Bầu Cua Tôm Cá" — clone trang /tro-choi-dan-gian/bau-cua
// (chunk gốc `43h098i1sii87.js`, module 23273). Luật ở `logic/bau_cua_logic.dart`.
//
// Web chỉ chơi được trong phòng online (máy chủ socket lắc xí ngầu). App chạy offline:
// người chơi làm "chủ phòng" trên máy mình, giữ nguyên bàn chơi, mức cược, cách trả
// thưởng và câu chữ. Xu lộc là điểm ảo — không có tiền thật ở bất kỳ đâu.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/games_content.dart';
import 'logic/bau_cua_logic.dart';
import 'widgets/confetti.dart';

class BauCuaScreen extends StatefulWidget {
  const BauCuaScreen({super.key});

  @override
  State<BauCuaScreen> createState() => _BauCuaScreenState();
}

class _BauCuaScreenState extends State<BauCuaScreen> with SingleTickerProviderStateMixin {
  // Web để máy chủ quyết định thời lượng; app tự đặt: lắc 1,5s, nghỉ 5s rồi dọn bàn.
  static const _rollTime = Duration(milliseconds: 1500);
  static const _cooldownTime = Duration(seconds: 5);

  // Màu pháo giấy khi thắng của web (vàng kim, đỏ thẫm, trắng).
  static const _winColors = [Color(0xFFD4AF37), Color(0xFF8B0000), Color(0xFFFFFFFF)];

  final _game = BauCuaGame();
  final _confetti = ConfettiController();
  late final AnimationController _bounce =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 500));

  GamesContent? _content;
  BauCuaOutcome? _outcome;
  Timer? _phaseTimer;

  bool get _rolling =>
      _game.phase == BauCuaPhase.rolling || _game.phase == BauCuaPhase.result;

  @override
  void initState() {
    super.initState();
    GamesContent.load().then((c) {
      if (mounted) setState(() => _content = c);
    });
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _bounce.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _bet(String id) {
    if (_game.placeBet(id)) setState(() {});
  }

  void _roll() {
    if (!_game.roll()) return;
    setState(() => _outcome = null);
    _bounce.repeat(reverse: true);
    _phaseTimer?.cancel();
    _phaseTimer = Timer(_rollTime, () {
      if (mounted) setState(_game.settle);
    });
  }

  void _open() {
    final outcome = _game.open();
    if (outcome == null) return;
    _bounce
      ..stop()
      ..value = 0;
    setState(() => _outcome = outcome.hadBets ? outcome : null);
    if (outcome.reward > 0) {
      _confetti.fire(particleCount: 100, spread: 70, origin: const Offset(.5, .6), colors: _winColors);
    }
    _phaseTimer?.cancel();
    _phaseTimer = Timer(_cooldownTime, _nextRound);
  }

  void _resetBalance() {
    _phaseTimer?.cancel();
    setState(() {
      _game.resetBalance();
      _outcome = null;
    });
  }

  // `bau_cua_reset`: dọn cược, đóng hộp kết quả, chờ ván mới.
  void _nextRound() {
    _phaseTimer?.cancel();
    if (!mounted) return;
    setState(() {
      if (_game.phase == BauCuaPhase.cooldown) _game.reset();
      _outcome = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = Responsive.isWide(context);
    final left = [_betGrid(), const SizedBox(height: 16), _dicePanel()];
    final right = [
      _balanceCard(),
      const SizedBox(height: 16),
      _chipCard(),
      const SizedBox(height: 16),
      _historyCard(),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Bầu Cua Tôm Cá')),
      body: SafeArea(
        top: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 16, bottom: 40),
                child: ContentFrame(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(),
                      const SizedBox(height: 18),
                      if (wide)
                        // iPad ngang: bàn cược + xí ngầu bên trái, xu/mức cược/lịch sử bên phải.
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: left,
                              ),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: right,
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _balanceCard(),
                        const SizedBox(height: 16),
                        ...left,
                        const SizedBox(height: 16),
                        _chipCard(),
                        const SizedBox(height: 16),
                        _historyCard(),
                      ],
                      const SizedBox(height: 20),
                      for (final note in [
                        _content?.bauCua.disclaimer ?? '',
                        _content?.disclaimer ?? '',
                      ])
                        if (note.isNotEmpty) ...[DisclaimerNote(note), const SizedBox(height: 10)],
                    ],
                  ),
                ),
              ),
            ),
            if (_outcome != null) Positioned.fill(child: _resultOverlay(_outcome!)),
            Positioned.fill(child: ConfettiLayer(controller: _confetti)),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final text = _content?.bauCua ?? const GamePageText();
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            'assets/games/menu-tro-choi-bau-cua.webp',
            width: Responsive.value(context, phone: 76.0, tablet: 104.0),
            height: Responsive.value(context, phone: 76.0, tablet: 104.0),
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text.title.isEmpty ? 'Bầu Cua Tôm Cá' : text.title,
                style: Responsive.isTablet(context) ? AppText.h1 : AppText.h2,
              ),
              if (text.intro.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(text.intro, style: AppText.body),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _balanceCard() {
    return AppCard(
      color: AppColors.surfaceWarm,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.toll_outlined, size: 20, color: AppColors.primaryDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${bauCuaFormat(_game.balance)} xu lộc',
                  style: AppText.sans(size: 16, weight: FontWeight.w700, color: AppColors.primaryDark),
                ),
              ),
              // Bổ sung của app: rút cược đặt nhầm trước khi lắc.
              if (_game.phase == BauCuaPhase.waiting && _game.bets.isNotEmpty)
                TextButton(
                  onPressed: () => setState(_game.clearBets),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.inkSoft,
                    minimumSize: const Size(44, 44),
                  ),
                  child: Text('Bỏ cược (${bauCuaFormat(_game.totalBet)})'),
                ),
            ],
          ),
          if (_game.isBroke) ...[
            const SizedBox(height: 8),
            GhostButton(
              label: 'Nhận lại ${bauCuaFormat(bauCuaStartBalance)} xu lộc',
              icon: Icons.refresh,
              expand: true,
              onPressed: () => setState(_game.refill),
            ),
          ] else ...[
            const SizedBox(height: 8),
            GhostButton(
              label: 'Reset tiền về ${bauCuaFormat(bauCuaStartBalance)} xu',
              icon: Icons.restart_alt,
              expand: true,
              onPressed: _game.phase == BauCuaPhase.waiting ? _resetBalance : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _betGrid() {
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final tileW = (c.maxWidth - 2 * gap) / 3;
      // Web dùng ô 4:3; trên iPhone ô hẹp nên cho cao hơn để đủ chỗ hình + chữ.
      final tileH = max(tileW * 3 / 4, 124.0);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final s in bauCuaSymbols)
            SizedBox(width: tileW, height: tileH, child: _betTile(s)),
        ],
      );
    });
  }

  Widget _betTile(BauCuaSymbol s) {
    final bet = _game.bets[s.id];
    final enabled = _game.canBet;
    return Opacity(
      opacity: enabled || bet != null ? 1 : .55,
      child: Stack(
        children: [
          Positioned.fill(
            child: AppCard(
              padding: const EdgeInsets.all(8),
              radius: 16,
              color: bet != null ? AppColors.surfaceWarm : AppColors.surface,
              borderColor: bet != null ? AppColors.primaryDeep : AppColors.line,
              onTap: enabled ? () => _bet(s.id) : null,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(child: Image.asset(s.asset, fit: BoxFit.contain)),
                  const SizedBox(height: 4),
                  Text(s.name, style: AppText.serif(size: 14.5)),
                ],
              ),
            ),
          ),
          if (bet != null)
            Positioned(
              top: 6,
              right: 6,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.tetRed,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '+${bauCuaFormat(bet)}',
                    style: AppText.sans(size: 11, weight: FontWeight.w700, color: AppColors.surface),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dicePanel() {
    final phase = _game.phase;
    final Widget button = switch (phase) {
      BauCuaPhase.waiting =>
        PrimaryButton(label: 'Lắc xí ngầu', icon: Icons.replay, onPressed: _roll),
      BauCuaPhase.cooldown => const PrimaryButton(
          label: 'Đang chuẩn bị ván mới…',
          icon: Icons.replay,
          onPressed: null,
        ),
      _ => PrimaryButton(
          label: 'Mở đĩa kết quả',
          icon: Icons.visibility_outlined,
          onPressed: phase == BauCuaPhase.result ? _open : null,
        ),
    };
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 14),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _Die(result: _game.dice[i], rolling: _rolling, bounce: _bounce),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 22),
          button,
        ],
      ),
    );
  }

  Widget _chipCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Eyebrow('Mức cược mỗi lần chọn', color: AppColors.inkMuted)),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, c) {
            const gap = 8.0;
            final w = (c.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final chip in bauCuaChips)
                  SizedBox(
                    width: w,
                    height: 46,
                    child: Material(
                      color: _game.chip == chip ? AppColors.primary : AppColors.bg,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _game.chip = chip),
                        child: Center(
                          child: Text(
                            '${bauCuaFormat(chip)} xu',
                            style: AppText.sans(
                              size: 13.5,
                              weight: FontWeight.w700,
                              color: _game.chip == chip ? AppColors.onPrimary : AppColors.inkSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _historyCard() {
    final history = _game.history;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.history, size: 17, color: AppColors.inkSoft),
            const SizedBox(width: 8),
            Text(
              'Lịch sử các ván gần đây',
              style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.inkSoft),
            ),
          ]),
          Divider(height: 22, color: AppColors.line),
          if (history.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                'Chưa có kết quả ván nào',
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          for (var i = 0; i < history.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  for (final id in history[i])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(bauCuaSymbol(id).icon, style: const TextStyle(fontSize: 19)),
                    ),
                  const Spacer(),
                  Text('Ván #${history.length - i}', style: AppText.caption.copyWith(fontSize: 11)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _resultOverlay(BauCuaOutcome o) {
    final won = o.reward > 0;
    return ColoredBox(
      color: Colors.black.withValues(alpha: .4),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(28),
          constraints: const BoxConstraints(maxWidth: 380),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: AppColors.surfaceWarm, shape: BoxShape.circle),
                child: Icon(Icons.emoji_events_outlined, size: 28, color: AppColors.primaryDeep),
              ),
              const SizedBox(height: 14),
              Text(
                won ? 'Thắng Lớn Đầu Năm!' : 'Chưa May Mắn Lần Này',
                style: AppText.h2,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                won
                    ? 'Bạn đã nhận thêm ${bauCuaFormat(o.reward)} xu lộc may mắn!'
                    : 'Vui là chính, thử vận may ở ván tiếp theo nhé!',
                style: AppText.body,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              PrimaryButton(label: 'Tiếp tục chơi', expand: true, onPressed: _nextRound),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một viên xí ngầu (JS: component `G`): khi lắc đổi mặt ngẫu nhiên mỗi 100ms và nảy lên xuống.
class _Die extends StatefulWidget {
  const _Die({required this.result, required this.rolling, required this.bounce});

  final String result;
  final bool rolling;
  final Animation<double> bounce;

  @override
  State<_Die> createState() => _DieState();
}

class _DieState extends State<_Die> {
  final _rnd = Random();
  late String _face = widget.result;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Die old) {
    super.didUpdateWidget(old);
    if (old.rolling != widget.rolling || old.result != widget.result) _sync();
  }

  void _sync() {
    _timer?.cancel();
    if (widget.rolling) {
      _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        setState(() => _face = bauCuaFaces[_rnd.nextInt(bauCuaFaces.length)]);
      });
    } else {
      _face = widget.result;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.bounce,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, widget.rolling ? -10 * Curves.easeOut.transform(widget.bounce.value) : 0),
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
        ),
        child: Image.asset(bauCuaSymbol(_face).asset, fit: BoxFit.contain, gaplessPlayback: true),
      ),
    );
  }
}
