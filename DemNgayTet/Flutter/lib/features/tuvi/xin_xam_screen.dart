// Màn "Xin xăm" — clone mục #fortune của tuvi-ai-three.vercel.app.
// Nguồn: home.html (#fortune), utilities-ui.js (shake/renderFortune/motionHandler),
// fortune-draw.js, fortune-reveal.js, fortune-report.js. Lời giải lấy từ
// assets/tuvi/xam_*.json (crawler/tuvi_xam_build.py chạy chính module JS của web).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/routes.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'xam/data/xam_history.dart';
import 'xam/data/xam_models.dart';
import 'xam/data/xam_repository.dart';
import 'xam/logic/xam_draw.dart';
import 'xam/widgets/xam_reading_view.dart';
import 'xam/widgets/xam_reveal_dialog.dart';
import 'xam/widgets/xam_sheets.dart';
import 'xam/widgets/xam_tube.dart';

class XinXamScreen extends StatefulWidget {
  const XinXamScreen({super.key});

  @override
  State<XinXamScreen> createState() => _XinXamScreenState();
}

class _XinXamScreenState extends State<XinXamScreen> with TickerProviderStateMixin {
  final _repo = XamRepository.instance;
  final _history = XamHistoryStore();
  final _scroll = ScrollController();
  final _readingScroll = ScrollController();
  final _resultKey = GlobalKey();

  late final AnimationController _shake = AnimationController(vsync: this, duration: XamRitual.shake);
  late final AnimationController _fall = AnimationController(vsync: this, duration: XamRitual.fall);

  XamMeta? _meta;
  Object? _loadError;
  XamSystem _system = XamSystem.guanyin;
  String _intent = XamIntent.generalKey;
  XamStageState _state = XamStageState.idle;
  String _message = XamTexts.idle;
  bool _busy = false;
  bool? _reduce; // null = theo cài đặt máy
  XamStick? _draw;
  bool _drawnHere = true;
  List<XamHistoryEntry> _entries = [];

  StreamSubscription<AccelerometerEvent>? _motion;
  List<double>? _lastAcc;
  bool _motionOn = false;
  String _motionLabel = XamTexts.btnMotion;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final meta = await _repo.meta();
      final entries = await _history.load();
      if (!mounted) return;
      setState(() {
        _meta = meta;
        _entries = entries;
      });
      unawaited(_repo.sticks(_system)); // nạp trước bộ đang chọn
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    _motion?.cancel();
    _shake.dispose();
    _fall.dispose();
    _scroll.dispose();
    _readingScroll.dispose();
    super.dispose();
  }

  bool get _reduced => _reduce ?? MediaQuery.of(context).disableAnimations;

  void _changeSystem(XamSystem s) {
    if (_busy || s == _system) return;
    setState(() {
      _system = s;
      _draw = null;
      _state = XamStageState.idle;
      _message = XamTexts.systemChanged;
    });
    unawaited(_repo.sticks(s));
  }

  Future<void> _shakeTube() async {
    if (_busy) return;
    final reduce = _reduced;
    setState(() {
      _busy = true;
      _draw = null;
      _state = XamStageState.shaking;
      _message = XamTexts.shaking;
    });
    try {
      final stick = await _repo.byId(uniformStick(), _system);
      if (!reduce) {
        unawaited(HapticFeedback.mediumImpact());
        _shake.value = 0;
        // Rung nhẹ theo từng nhịp lắc.
        final ticker = Timer.periodic(XamRitual.shakeCycle, (_) => HapticFeedback.lightImpact());
        await _shake.forward();
        ticker.cancel();
        if (!mounted) return;
        setState(() {
          _state = XamStageState.falling;
          _message = XamTexts.falling;
        });
        _fall.value = 0;
        await _fall.forward();
        unawaited(HapticFeedback.heavyImpact());
      }
      if (!mounted) return;
      setState(() {
        _draw = stick;
        _drawnHere = true;
        _state = XamStageState.landed;
        _message = XamTexts.landed(stick.id, stick.title, reduced: reduce);
      });
      _entries = await _history.add(
          XamHistoryEntry(system: _system, id: stick.id, intent: _intent, at: DateTime.now()));
      if (!mounted) return;
      final details = await showXamReveal(context, stick, reduced: reduce);
      if (details) _scrollToResult();
    } catch (e) {
      if (mounted) {
        setState(() {
          _draw = null;
          _state = XamStageState.idle;
          _message = e is StateError ? e.message : e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _scrollToResult() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Responsive.isWide(context)) {
        if (_readingScroll.hasClients) _readingScroll.jumpTo(0);
        return;
      }
      final ctx = _resultKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: _reduced ? Duration.zero : const Duration(milliseconds: 500), curve: Curves.easeInOut);
      }
    });
  }

  // Lắc điện thoại: cùng ngưỡng và cách tự tắt sau một lượt như `motionHandler` của web.
  void _toggleMotion() {
    if (_motionOn) {
      _stopMotion(XamTexts.btnMotion);
      return;
    }
    try {
      _lastAcc = null;
      _motion = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
        (e) {
          if (!_motionOn || _busy) return;
          final v = [e.x, e.y, e.z];
          if (XamRitual.isShake(_lastAcc, v)) {
            _stopMotion(XamTexts.btnMotionAgain);
            _shakeTube();
          }
          _lastAcc = v;
        },
        onError: (_) {
          _stopMotion(XamTexts.btnMotion);
          if (mounted) setState(() => _message = XamTexts.motionUnsupported);
        },
        cancelOnError: true,
      );
      setState(() {
        _motionOn = true;
        _motionLabel = XamTexts.btnMotionActive;
        _message = XamTexts.motionOn;
      });
    } catch (_) {
      setState(() => _message = XamTexts.motionUnsupported);
    }
  }

  void _stopMotion(String label) {
    _motion?.cancel();
    _motion = null;
    if (mounted) {
      setState(() {
        _motionOn = false;
        _motionLabel = label;
      });
    }
  }

  Future<void> _openStick(XamSystem system, int id, {String? intent}) async {
    final stick = await _repo.byId(id, system);
    if (!mounted) return;
    setState(() {
      _system = system;
      _draw = stick;
      _drawnHere = false;
      _state = XamStageState.landed;
      if (intent != null) _intent = intent;
      _message = 'Đang xem quẻ ${stick.id}: ${stick.title}.';
    });
    _scrollToResult();
  }

  Future<void> _browse() async {
    final meta = _meta;
    if (meta == null || _busy) return;
    final pick = await showXamBrowser(context, meta: meta, initial: _system);
    if (pick != null) await _openStick(pick.system, pick.id);
  }

  Future<void> _showHistory() async {
    final meta = _meta;
    if (meta == null || _busy) return;
    final e = await showXamHistory(context, meta: meta, entries: _entries, onClear: () async {
      await _history.clear();
      if (mounted) setState(() => _entries = []);
    });
    if (e != null) await _openStick(e.system, e.id, intent: e.intent);
  }

  @override
  Widget build(BuildContext context) {
    final meta = _meta;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Xin xăm'),
        actions: [
          IconButton(tooltip: 'Quẻ đã rút', onPressed: meta == null ? null : _showHistory, icon: const Icon(Icons.history)),
          IconButton(
              tooltip: 'Tra cứu 100 quẻ', onPressed: meta == null ? null : _browse, icon: const Icon(Icons.menu_book_outlined)),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _loadError != null
            ? Center(
                child: ContentFrame.reading(
                  child: ErrorRetry(message: 'Chưa đọc được dữ liệu quẻ trong máy.', onRetry: _load),
                ),
              )
            : meta == null
                ? Center(child: CircularProgressIndicator(color: AppColors.primaryDeep))
                : LayoutBuilder(builder: (context, c) => Responsive.isWide(context) ? _wide(meta) : _narrow(meta)),
      ),
    );
  }

  Widget _intro() => PageIntro(
        eyebrow: 'MỘT KHOẢNG LẶNG · MỘT ĐIỀU CHIÊM NGHIỆM',
        title: 'Xin xăm online',
        description: 'Quan Âm Thượng · Trung · Hạ và Quỷ Cốc · Đọc thơ, dịch nghĩa và luận quẻ',
        trailing: Responsive.isTablet(context)
            ? GhostButton(
                label: 'Xem lịch ngày tốt', onPressed: () => Navigator.pushNamed(context, AppRoutes.ngayTot))
            : null,
      );

  /// iPhone / iPad dọc: một cột — nghi thức rồi lời giải bên dưới (như web mobile).
  Widget _narrow(XamMeta meta) {
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.only(top: 16, bottom: 40),
      child: ContentFrame.reading(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(),
            if (!Responsive.isTablet(context)) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: GhostButton(
                    label: 'Xem lịch ngày tốt', onPressed: () => Navigator.pushNamed(context, AppRoutes.ngayTot)),
              ),
            ],
            const SizedBox(height: 20),
            _ritual(meta),
            const SizedBox(height: 20),
            KeyedSubtree(key: _resultKey, child: _resultOrWelcome(meta)),
          ],
        ),
      ),
    );
  }

  /// iPad ngang: ống xăm bên trái, lời giải cuộn riêng bên phải.
  Widget _wide(XamMeta meta) {
    final g = Responsive.gutter(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 440,
              child: SingleChildScrollView(
                controller: _scroll,
                padding: EdgeInsets.fromLTRB(g, 16, 12, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [_intro(), const SizedBox(height: 20), _ritual(meta)],
                ),
              ),
            ),
            VerticalDivider(width: 1, color: AppColors.line),
            Expanded(
              child: SingleChildScrollView(
                controller: _readingScroll,
                padding: EdgeInsets.fromLTRB(24, 20, g, 40),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: Responsive.readingWidth),
                    child: _resultOrWelcome(meta),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ritual(XamMeta meta) {
    final note = _system == XamSystem.guanyin ? XamTexts.noteGuanyin : XamTexts.noteGuigu;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Chọn bộ xăm', style: AppText.bodyStrong),
          const SizedBox(height: 8),
          for (final s in XamSystem.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _systemOption(s),
            ),
          Text(note, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
          const SizedBox(height: 6),
          Text(XamTexts.scopeNote, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
          const SizedBox(height: 14),
          Text('Điều đang băn khoăn thuộc về', style: AppText.bodyStrong),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in meta.intents)
                ChoiceChip(
                  label: Text(i.label),
                  selected: _intent == i.key,
                  onSelected: _busy ? null : (_) => setState(() => _intent = i.key),
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(color: AppColors.lineStrong),
                  labelStyle: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.onPrimary),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 8),
          XamTube(
            state: _state,
            shake: _shake,
            fall: _fall,
            label: _system.upper,
            number: _draw?.paddedId ?? '',
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: XamTexts.btnShake,
            icon: Icons.auto_awesome,
            large: true,
            expand: true,
            loading: _busy,
            onPressed: _busy ? null : _shakeTube,
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: _motionLabel,
            icon: _motionOn ? Icons.vibration : Icons.screen_rotation_alt,
            expand: true,
            onPressed: _toggleMotion,
          ),
          const SizedBox(height: 4),
          CheckboxListTile(
            value: _reduced,
            onChanged: (v) => setState(() => _reduce = v),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: AppColors.primaryDeep,
            title: Text(XamTexts.reduceMotion, style: AppText.sans(size: 14)),
          ),
          Semantics(
            liveRegion: true,
            child: Text(_message, style: AppText.sans(size: 14.5, color: AppColors.inkSoft)),
          ),
          const SizedBox(height: 12),
          _method(),
        ],
      ),
    );
  }

  Widget _systemOption(XamSystem s) {
    final selected = s == _system;
    return Material(
      color: selected ? AppColors.surfaceWarm : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? AppColors.primaryDeep : AppColors.line, width: selected ? 1.6 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _busy ? null : () => _changeSystem(s),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: selected ? AppColors.primaryDark : AppColors.inkMuted, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s == XamSystem.guanyin ? XamTexts.optionGuanyin : XamTexts.optionGuigu,
                      style: AppText.sans(size: 14.5, weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _method() {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(XamTexts.methodTitle, style: AppText.bodyStrong),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in XamTexts.method)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(p, style: AppText.sans(size: 13.5, color: AppColors.inkSoft)),
            ),
          TextButton(
            onPressed: () => launchUrl(Uri.parse(XamTexts.methodLink), mode: LaunchMode.externalApplication),
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark, padding: EdgeInsets.zero),
            child: const Text(XamTexts.methodLinkLabel),
          ),
        ],
      ),
    );
  }

  Widget _resultOrWelcome(XamMeta meta) {
    final f = _draw;
    if (f == null || _state != XamStageState.landed) {
      return AppCard(
        color: AppColors.surfaceWarm,
        child: Column(
          children: [
            Text('✦', style: AppText.serif(size: 28, color: AppColors.primaryDark)),
            const SizedBox(height: 8),
            Text(XamTexts.welcomeTitle, textAlign: TextAlign.center, style: AppText.h2),
            const SizedBox(height: 10),
            Text(XamTexts.welcomeBody, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: 10),
            Text(XamTexts.welcomeNote, textAlign: TextAlign.center, style: AppText.caption),
          ],
        ),
      );
    }
    return AppCard(
      padding: EdgeInsets.all(Responsive.value(context, phone: 18.0, tablet: 26.0)),
      child: XamReadingView(
        stick: f,
        intent: meta.intent(_intent),
        intents: meta.intents,
        drawn: _drawnHere,
        onIntentChanged: (i) => setState(() => _intent = i.key),
      ),
    );
  }
}
