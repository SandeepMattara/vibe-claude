import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _method = MethodChannel('ghiphatlai/native');
const _events = EventChannel('ghiphatlai/mouse');

// ───────────────────────── adb ─────────────────────────

class Tools {
  static String? adb;

  static void locate() {
    final home = Platform.environment['HOME'] ?? '';
    for (final c in [
      '$home/Library/Android/sdk/platform-tools/adb',
      '/opt/homebrew/bin/adb',
      '/usr/local/bin/adb',
    ]) {
      if (File(c).existsSync()) {
        adb = c;
        return;
      }
    }
  }

  static Future<String> run(List<String> args, {String? serial}) async {
    if (adb == null) return '';
    try {
      final r = await Process.run(adb!, [
        if (serial != null) ...['-s', serial],
        ...args,
      ]).timeout(const Duration(seconds: 10));
      return '${r.stdout}${r.stderr}';
    } catch (_) {
      return '';
    }
  }
}

// ───────────────────────── Dữ liệu bản ghi ─────────────────────────

class Act {
  int tMs; // thời điểm bắt đầu, tính từ cú bấm đầu tiên
  int x1, y1, x2, y2;
  int durMs; // 0 = bấm nhanh; >0 = giữ lâu / kéo
  Act(this.tMs, this.x1, this.y1, this.x2, this.y2, this.durMs);

  bool get isSwipe => (x1 != x2 || y1 != y2) || durMs > 0;
  bool get isMove => (x1 - x2).abs() + (y1 - y2).abs() > 0;

  String describe() {
    if (!isSwipe) return 'Bấm ($x1, $y1)';
    if (!isMove) return 'Giữ ($x1, $y1) ${durMs}ms';
    return 'Kéo ($x1, $y1) → ($x2, $y2) ${durMs}ms';
  }

  Map<String, dynamic> toJson() => {
    't': tMs,
    'x1': x1,
    'y1': y1,
    'x2': x2,
    'y2': y2,
    'd': durMs,
  };
  static Act fromJson(Map<String, dynamic> j) =>
      Act(j['t'], j['x1'], j['y1'], j['x2'], j['y2'], j['d'] ?? 0);
}

class Recording {
  String name;
  int w, h; // kích thước màn hình phụ lúc ghi
  List<Act> acts;
  Recording(this.name, this.w, this.h, this.acts);

  int get totalMs =>
      acts.isEmpty ? 0 : acts.map((a) => a.tMs + a.durMs).reduce(math.max);

  Map<String, dynamic> toJson() => {
    'name': name,
    'w': w,
    'h': h,
    'acts': acts.map((a) => a.toJson()).toList(),
  };
  static Recording fromJson(Map<String, dynamic> j) => Recording(
    j['name'],
    j['w'],
    j['h'],
    (j['acts'] as List).map((e) => Act.fromJson(e)).toList(),
  );
}

// ───────────────────────── Trạng thái ứng dụng ─────────────────────────

class AppModel extends ChangeNotifier {
  // môi trường
  String? serial;
  String deviceName = '';
  int? displayId;
  int dispW = 0, dispH = 0;
  List<double>? window; // [x, y, w, h] cửa sổ scrcpy
  Timer? _timer;
  bool _polling = false;

  // ghi
  bool recording = false;
  List<Act> current = [];
  StreamSubscription? _sub;
  double? _t0;
  _Down? _down;

  // phát
  bool playing = false;
  bool _stop = false;
  int playIter = 0, playStep = 0, playLoops = 1;
  Recording? playing_;
  final log = <String>[];

  // lưu trữ
  List<String> saved = [];
  static String get dir => '${Platform.environment['HOME']}/.ghi_phat_lai';

  AppModel() {
    Tools.locate();
    refreshSaved();
    poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  void addLog(String s) {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    log.insert(0, '${two(n.hour)}:${two(n.minute)}:${two(n.second)} $s');
    if (log.length > 100) log.removeLast();
    notifyListeners();
  }

  // ── nhận diện máy / màn hình phụ ──

  Future<void> poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final out = await Tools.run(['devices', '-l']);
      String? s;
      String name = '';
      for (final line in LineSplitter.split(out)) {
        final p = line.split(RegExp(r'\s+'));
        if (p.length >= 2 && p[1] == 'device') {
          s = p[0];
          final m = RegExp(r'model:(\S+)').firstMatch(line);
          name = m?.group(1) ?? p[0];
          break;
        }
      }
      int? did;
      int w = 0, h = 0;
      if (s != null) {
        final d = await Tools.run(['shell', 'dumpsys', 'display'], serial: s);
        final ms = RegExp(
          r'DisplayInfo\{"scrcpy", displayId (\d+).*?real (\d+) x (\d+)',
        ).allMatches(d).toList();
        if (ms.isNotEmpty) {
          did = int.parse(ms.last.group(1)!);
          w = int.parse(ms.last.group(2)!);
          h = int.parse(ms.last.group(3)!);
        }
      }
      List<double>? win;
      try {
        final r = await _method.invokeMethod<List<Object?>>('scrcpyWindow');
        win = r?.map((e) => (e as num).toDouble()).toList();
      } catch (_) {}
      serial = s;
      deviceName = name;
      displayId = did;
      dispW = w;
      dispH = h;
      window = win;
      notifyListeners();
    } finally {
      _polling = false;
    }
  }

  bool get ready => serial != null && displayId != null && window != null;

  // ── ghi ──

  void startRecording() {
    current = [];
    _t0 = null;
    _down = null;
    recording = true;
    _sub = _events.receiveBroadcastStream().listen(_onEvent);
    notifyListeners();
  }

  void stopRecording() {
    _sub?.cancel();
    _sub = null;
    recording = false;
    _down = null;
    notifyListeners();
  }

  /// Quy tọa độ chuột toàn cục → tọa độ trên màn hình điện thoại. null nếu ngoài khung hình.
  List<double>? _toDev(double gx, double gy, List win, {bool clamp = false}) {
    if (dispW == 0 || dispH == 0) return null;
    final wx = (win[0] as num).toDouble(), wy = (win[1] as num).toDouble();
    final ww = (win[2] as num).toDouble(), wh = (win[3] as num).toDouble();
    var cw = ww, ch = ww * dispH / dispW;
    if (ch > wh) {
      ch = wh;
      cw = wh * dispW / dispH;
    }
    final cx0 = wx + (ww - cw) / 2;
    final cy0 = wy + wh - ch; // thanh tiêu đề nằm phía trên
    var dx = (gx - cx0) / cw * dispW;
    var dy = (gy - cy0) / ch * dispH;
    final inside = dx >= 0 && dx < dispW && dy >= 0 && dy < dispH;
    if (!inside && !clamp) return null;
    dx = dx.clamp(0, dispW - 1).toDouble();
    dy = dy.clamp(0, dispH - 1).toDouble();
    return [dx, dy];
  }

  void _onEvent(dynamic e) {
    final m = Map<String, dynamic>.from(e as Map);
    final type = m['type'] as String;
    final win = m['win'] as List?;
    final gx = (m['x'] as num).toDouble(), gy = (m['y'] as num).toDouble();
    final t = (m['t'] as num).toDouble();
    if (type == 'down') {
      if (win == null) return;
      final p = _toDev(gx, gy, win);
      if (p == null) return; // bấm ngoài cửa sổ game → bỏ qua
      _down = _Down(t, p, p, win);
    } else if (_down != null) {
      final d = _down!;
      final p = _toDev(gx, gy, d.win, clamp: true) ?? d.last;
      d.last = p;
      if (type == 'up') {
        _down = null;
        _finish(d, t);
      }
    }
  }

  void _finish(_Down d, double tUp) {
    _t0 ??= d.t;
    final dur = (tUp - d.t).round();
    final dist = math.sqrt(
      math.pow(d.last[0] - d.start[0], 2) + math.pow(d.last[1] - d.start[1], 2),
    );
    final x1 = d.start[0].round(), y1 = d.start[1].round();
    Act a;
    if (dist > 25) {
      a = Act(
        (d.t - _t0!).round(),
        x1,
        y1,
        d.last[0].round(),
        d.last[1].round(),
        math.max(dur, 80),
      );
    } else if (dur < 350) {
      a = Act((d.t - _t0!).round(), x1, y1, x1, y1, 0);
    } else {
      a = Act((d.t - _t0!).round(), x1, y1, x1, y1, dur);
    }
    current = [...current, a];
    notifyListeners();
  }

  /// Đổi khoảng chờ trước bước i (so với bước trước), các bước sau dịch theo.
  void setGap(int i, int gapMs) {
    if (i < 0 || i >= current.length) return;
    final prev = i == 0 ? 0 : current[i - 1].tMs;
    final delta = (prev + gapMs) - current[i].tMs;
    for (var k = i; k < current.length; k++) {
      current[k].tMs += delta;
    }
    notifyListeners();
  }

  void removeAct(int i) {
    final a = current[i];
    final gap = a.tMs - (i == 0 ? 0 : current[i - 1].tMs);
    current.removeAt(i);
    // giữ nhịp: các bước sau dịch lên đúng bằng khoảng chờ đã bỏ
    for (var k = i; k < current.length; k++) {
      current[k].tMs -= gap;
    }
    if (i == 0 && current.isNotEmpty) {
      final base = current.first.tMs;
      for (final x in current) {
        x.tMs -= base;
      }
    }
    notifyListeners();
  }

  void clearCurrent() {
    current = [];
    notifyListeners();
  }

  // ── lưu / mở ──

  Future<void> refreshSaved() async {
    final d = Directory(dir);
    if (!d.existsSync()) {
      saved = [];
      notifyListeners();
      return;
    }
    saved =
        d
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
            .toList()
          ..sort();
    notifyListeners();
  }

  Future<void> save(String name) async {
    final n = name.trim().isEmpty ? 'ban-ghi' : name.trim();
    await Directory(dir).create(recursive: true);
    final rec = Recording(n, dispW, dispH, current);
    await File(
      '$dir/$n.json',
    ).writeAsString(const JsonEncoder.withIndent('  ').convert(rec.toJson()));
    addLog('Đã lưu "$n" (${current.length} bước)');
    await refreshSaved();
  }

  Future<Recording?> load(String name) async {
    final f = File('$dir/$name.json');
    if (!f.existsSync()) return null;
    return Recording.fromJson(jsonDecode(await f.readAsString()));
  }

  Future<void> delete(String name) async {
    final f = File('$dir/$name.json');
    if (f.existsSync()) await f.delete();
    await refreshSaved();
  }

  // ── phát lại ──

  void stopPlay() {
    _stop = true;
    notifyListeners();
  }

  Future<void> _waitUntil(Stopwatch sw, double ms) async {
    while (!_stop) {
      final left = ms - sw.elapsedMilliseconds;
      if (left <= 0) return;
      await Future.delayed(
        Duration(milliseconds: left > 30 ? 20 : left.ceil()),
      );
    }
  }

  Future<void> play(
    Recording rec, {
    int loops = 1,
    double speed = 1,
    int gapMs = 1000,
  }) async {
    if (!ready || Tools.adb == null || rec.acts.isEmpty || playing) return;
    final d = displayId!;
    final sx = dispW / rec.w, sy = dispH / rec.h;
    playing = true;
    _stop = false;
    playIter = 0;
    playStep = 0;
    playLoops = loops;
    playing_ = rec;
    notifyListeners();
    addLog(
      'Phát "${rec.name}" (${loops == 0 ? 'vô hạn' : '$loops vòng'}, x$speed)',
    );

    Process? sh;
    try {
      sh = await Process.start(Tools.adb!, ['-s', serial!, 'shell']);
      sh.stdout.drain();
      sh.stderr.drain();
      String cmd(Act a) {
        final x1 = (a.x1 * sx).round(), y1 = (a.y1 * sy).round();
        final x2 = (a.x2 * sx).round(), y2 = (a.y2 * sy).round();
        if (!a.isSwipe) return 'input -d $d tap $x1 $y1 &';
        final dur = math.max(60, (a.durMs / speed).round());
        return 'input -d $d swipe $x1 $y1 $x2 $y2 $dur &';
      }

      while (!_stop && (loops == 0 || playIter < loops)) {
        playIter++;
        final sw = Stopwatch()..start();
        for (var i = 0; i < rec.acts.length && !_stop; i++) {
          final a = rec.acts[i];
          await _waitUntil(sw, a.tMs / speed);
          if (_stop) break;
          sh.stdin.writeln(cmd(a));
          playStep = i + 1;
          notifyListeners();
        }
        if (_stop) break;
        await _waitUntil(sw, rec.totalMs / speed + 150);
        addLog('Xong vòng $playIter');
        if (loops == 0 || playIter < loops) {
          final g = Stopwatch()..start();
          await _waitUntil(g, gapMs.toDouble());
        }
      }
      addLog(_stop ? 'Đã dừng' : 'Đã xong');
    } catch (e) {
      addLog('Lỗi phát lại: $e');
    } finally {
      try {
        sh?.stdin.writeln('exit');
        await sh?.stdin.close();
      } catch (_) {}
      sh?.kill();
      playing = false;
      notifyListeners();
    }
  }
}

class _Down {
  final double t;
  final List<double> start;
  List<double> last;
  final List win;
  _Down(this.t, this.start, this.last, this.win);
}
