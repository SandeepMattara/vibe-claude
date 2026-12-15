import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'main.dart' show Tools;

// ───────────────────────── Mô hình kịch bản ─────────────────────────

enum StepType { tap, waitColor, wait }

class ClickStep {
  StepType type;
  int x;
  int y;
  int delayMs; // chờ sau khi thực hiện bước
  int color; // 0xRRGGBB, dùng cho waitColor
  int tol; // sai số mỗi kênh màu
  int timeoutMs; // waitColor: quá hạn thì dừng
  ClickStep({
    required this.type,
    this.x = 0,
    this.y = 0,
    this.delayMs = 800,
    this.color = 0,
    this.tol = 30,
    this.timeoutMs = 60000,
  });

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'x': x,
    'y': y,
    'delayMs': delayMs,
    'color': color,
    'tol': tol,
    'timeoutMs': timeoutMs,
  };

  static ClickStep fromJson(Map<String, dynamic> j) => ClickStep(
    type: StepType.values.firstWhere(
      (e) => e.name == j['type'],
      orElse: () => StepType.tap,
    ),
    x: j['x'] ?? 0,
    y: j['y'] ?? 0,
    delayMs: j['delayMs'] ?? 800,
    color: j['color'] ?? 0,
    tol: j['tol'] ?? 30,
    timeoutMs: j['timeoutMs'] ?? 60000,
  );

  String get hex => '#${color.toRadixString(16).padLeft(6, '0').toUpperCase()}';

  String describe() {
    switch (type) {
      case StepType.tap:
        return 'Bấm ($x, $y) · chờ $delayMs ms';
      case StepType.waitColor:
        return 'Chờ pixel ($x, $y) = $hex (±$tol) · tối đa ${timeoutMs ~/ 1000}s · chờ thêm $delayMs ms';
      case StepType.wait:
        return 'Chờ $delayMs ms';
    }
  }
}

class _Shot {
  final ui.Image image;
  final ByteData rgba;
  _Shot(this.image, this.rgba);
  int get w => image.width;
  int get h => image.height;
  int pixel(int x, int y) {
    x = x.clamp(0, w - 1);
    y = y.clamp(0, h - 1);
    final i = (y * w + x) * 4;
    return (rgba.getUint8(i) << 16) |
        (rgba.getUint8(i + 1) << 8) |
        rgba.getUint8(i + 2);
  }
}

// ───────────────────────── Trang Auto click ─────────────────────────

class AutoClickPage extends StatefulWidget {
  final String? serial;
  final List<(int, String)> displays; // (display id, nhãn)
  const AutoClickPage({
    super.key,
    required this.serial,
    this.displays = const [],
  });

  @override
  State<AutoClickPage> createState() => _AutoClickPageState();
}

class _AutoClickPageState extends State<AutoClickPage> {
  final steps = <ClickStep>[];
  _Shot? shot;
  int? displayId; // id display Android để gửi click
  String? sfId; // id SurfaceFlinger để chụp
  String info = 'Bấm "Chụp màn hình phụ" để bắt đầu';
  StepType addMode = StepType.tap;
  int newDelay = 800;
  int loops = 0; // 0 = vô hạn
  bool running = false;
  bool stopFlag = false;
  int iteration = 0;
  int currentStep = -1;
  final log = <String>[];
  String scriptName = 'kich-ban-1';
  final delayCtl = TextEditingController(text: '800');
  final loopsCtl = TextEditingController(text: '0');
  final nameCtl = TextEditingController(text: 'kich-ban-1');
  List<String> saved = [];

  static String get _dir =>
      '${Platform.environment['HOME']}/.man_hinh_phu/scripts';

  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  @override
  void dispose() {
    delayCtl.dispose();
    loopsCtl.dispose();
    nameCtl.dispose();
    stopFlag = true;
    super.dispose();
  }

  void _log(String s) {
    final t = TimeOfDay.now();
    final line =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} $s';
    if (!mounted) return;
    setState(() {
      log.insert(0, line);
      if (log.length > 80) log.removeLast();
    });
  }

  // ── adb ──

  Future<void> _detectDisplays() async {
    final s = widget.serial;
    if (s == null) return;
    // Màn hình phụ đang chọn (nếu chưa chọn hoặc đã tắt thì lấy cái đầu tiên)
    if (widget.displays.isEmpty) {
      displayId = null;
      sfId = null;
      return;
    }
    if (!widget.displays.any((d) => d.$1 == displayId)) {
      displayId = widget.displays.first.$1;
    }
    final d = await Tools.adbRun(['shell', 'dumpsys', 'display'], serial: s);
    // uniqueId nối display Android với display của SurfaceFlinger (dùng để chụp)
    String? uid;
    for (final m in RegExp(
      r'DisplayInfo\{"scrcpy", displayId (\d+).*?uniqueId "([^"]+)"',
    ).allMatches(d)) {
      if (int.parse(m.group(1)!) == displayId) uid = m.group(2);
    }
    final sf = await Tools.adbRun([
      'shell',
      'dumpsys',
      'SurfaceFlinger',
      '--display-id',
    ], serial: s);
    String? id;
    for (final line in LineSplitter.split(sf)) {
      if (uid != null && line.contains('uniqueId="$uid"')) {
        final m = RegExp(r'Display (\d+)').firstMatch(line);
        if (m != null) id = m.group(1);
      }
    }
    sfId = id;
  }

  Future<_Shot?> _capture({bool redetect = false}) async {
    final s = widget.serial;
    if (s == null || Tools.adb == null) return null;
    if (redetect || sfId == null || displayId == null) await _detectDisplays();
    if (sfId == null) return null;
    try {
      final r = await Process.run(
        Tools.adb!,
        ['-s', s, 'exec-out', 'screencap', '-p', '-d', sfId!],
        environment: Tools.env,
        stdoutEncoding: null,
      ).timeout(const Duration(seconds: 10));
      final bytes = Uint8List.fromList(r.stdout as List<int>);
      if (bytes.length < 100) return null;
      final img = await _decode(bytes);
      final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null) return null;
      return _Shot(img, bd);
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image> _decode(Uint8List bytes) {
    final c = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, c.complete);
    return c.future;
  }

  Future<void> _tapDevice(int x, int y) async {
    await Tools.adbRun([
      'shell',
      'input',
      '-d',
      '$displayId',
      'tap',
      '$x',
      '$y',
    ], serial: widget.serial);
  }

  Future<void> _takeShot() async {
    setState(() => info = 'Đang chụp…');
    final s = await _capture(redetect: true);
    if (!mounted) return;
    setState(() {
      if (s == null) {
        info = displayId == null
            ? 'Không thấy màn hình phụ. Hãy bật màn hình phụ ở tab bên cạnh rồi đưa game lên.'
            : 'Không chụp được màn hình phụ.';
      } else {
        shot = s;
        info =
            'Màn hình phụ ${s.w}×${s.h} (display $displayId). Bấm lên ảnh để thêm bước.';
      }
    });
  }

  // ── kịch bản ──

  void _addAt(int x, int y) {
    final s = shot;
    if (s == null) return;
    setState(() {
      if (addMode == StepType.waitColor) {
        steps.add(
          ClickStep(
            type: StepType.waitColor,
            x: x,
            y: y,
            color: s.pixel(x, y),
            delayMs: 300,
          ),
        );
      } else {
        steps.add(ClickStep(type: StepType.tap, x: x, y: y, delayMs: newDelay));
      }
    });
  }

  Future<void> _editStep(int i) async {
    final st = steps[i];
    final delay = TextEditingController(text: '${st.delayMs}');
    final tol = TextEditingController(text: '${st.tol}');
    final tout = TextEditingController(text: '${st.timeoutMs ~/ 1000}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Sửa bước ${i + 1}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: delay,
              decoration: const InputDecoration(labelText: 'Chờ sau bước (ms)'),
            ),
            if (st.type == StepType.waitColor) ...[
              TextField(
                controller: tol,
                decoration: const InputDecoration(
                  labelText: 'Sai số màu (0–255)',
                ),
              ),
              TextField(
                controller: tout,
                decoration: const InputDecoration(
                  labelText: 'Chờ tối đa (giây)',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        st.delayMs = int.tryParse(delay.text) ?? st.delayMs;
        st.tol = int.tryParse(tol.text) ?? st.tol;
        st.timeoutMs = (int.tryParse(tout.text) ?? st.timeoutMs ~/ 1000) * 1000;
      });
    }
  }

  Future<void> _addWait() async {
    setState(() => steps.add(ClickStep(type: StepType.wait, delayMs: 1000)));
    await _editStep(steps.length - 1);
  }

  bool _match(_Shot s, ClickStep st) {
    final p = s.pixel(st.x, st.y);
    int d(int a, int b) => (a - b).abs();
    return d((p >> 16) & 255, (st.color >> 16) & 255) <= st.tol &&
        d((p >> 8) & 255, (st.color >> 8) & 255) <= st.tol &&
        d(p & 255, st.color & 255) <= st.tol;
  }

  Future<void> _sleep(int ms) async {
    var left = ms;
    while (left > 0 && !stopFlag) {
      final n = left > 200 ? 200 : left;
      await Future.delayed(Duration(milliseconds: n));
      left -= n;
    }
  }

  Future<void> _run() async {
    if (steps.isEmpty || widget.serial == null) return;
    await _detectDisplays();
    if (displayId == null) {
      _log('Không thấy màn hình phụ — dừng');
      return;
    }
    setState(() {
      running = true;
      stopFlag = false;
      iteration = 0;
    });
    _log('Bắt đầu (${loops == 0 ? 'lặp vô hạn' : '$loops vòng'})');
    var reason = 'Đã xong';
    outer:
    while (!stopFlag && (loops == 0 || iteration < loops)) {
      iteration++;
      if (mounted) setState(() {});
      for (var i = 0; i < steps.length; i++) {
        if (stopFlag) break outer;
        final st = steps[i];
        if (mounted) setState(() => currentStep = i);
        switch (st.type) {
          case StepType.tap:
            await _tapDevice(st.x, st.y);
            break;
          case StepType.wait:
            break;
          case StepType.waitColor:
            final deadline = DateTime.now().add(
              Duration(milliseconds: st.timeoutMs),
            );
            var found = false;
            while (!stopFlag && DateTime.now().isBefore(deadline)) {
              final s = await _capture();
              if (s != null && _match(s, st)) {
                found = true;
                break;
              }
              await _sleep(300);
            }
            if (stopFlag) break outer;
            if (!found) {
              reason =
                  'Hết giờ chờ ở bước ${i + 1} (vòng $iteration) — đã dừng';
              break outer;
            }
            break;
        }
        await _sleep(st.delayMs);
      }
      _log('Xong vòng $iteration');
    }
    if (stopFlag) reason = 'Đã dừng';
    _log(reason);
    if (mounted) {
      setState(() {
        running = false;
        currentStep = -1;
      });
    }
  }

  // ── lưu / mở ──

  Future<void> _refreshSaved() async {
    final d = Directory(_dir);
    if (!d.existsSync()) {
      setState(() => saved = []);
      return;
    }
    final names =
        d
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
            .toList()
          ..sort();
    if (mounted) setState(() => saved = names);
  }

  Future<void> _save() async {
    final name = scriptName.trim().isEmpty ? 'kich-ban' : scriptName.trim();
    await Directory(_dir).create(recursive: true);
    await File('$_dir/$name.json').writeAsString(
      const JsonEncoder.withIndent(
        '  ',
      ).convert({'steps': steps.map((s) => s.toJson()).toList()}),
    );
    _log('Đã lưu "$name"');
    _refreshSaved();
  }

  Future<void> _load(String name) async {
    final f = File('$_dir/$name.json');
    if (!f.existsSync()) return;
    final j = jsonDecode(await f.readAsString());
    setState(() {
      steps
        ..clear()
        ..addAll((j['steps'] as List).map((e) => ClickStep.fromJson(e)));
      scriptName = name;
      nameCtl.text = name;
    });
    _log('Đã mở "$name"');
  }

  // ── giao diện ──

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: _previewPane(cs)),
          const SizedBox(width: 16),
          Expanded(flex: 6, child: _controlPane(cs)),
        ],
      ),
    );
  }

  Widget _previewPane(ColorScheme cs) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FilledButton.icon(
                  onPressed: running || widget.serial == null
                      ? null
                      : _takeShot,
                  icon: const Icon(Icons.photo_camera, size: 18),
                  label: const Text('Chụp màn hình phụ'),
                ),
                const SizedBox(width: 12),
                if (widget.displays.length > 1) ...[
                  DropdownButton<int>(
                    value: widget.displays.any((d) => d.$1 == displayId)
                        ? displayId
                        : widget.displays.first.$1,
                    underline: const SizedBox(),
                    items: [
                      for (final d in widget.displays)
                        DropdownMenuItem(value: d.$1, child: Text(d.$2)),
                    ],
                    onChanged: running
                        ? null
                        : (v) => setState(() {
                            displayId = v;
                            sfId = null;
                            shot = null;
                          }),
                  ),
                  const SizedBox(width: 12),
                ],
                SegmentedButton<StepType>(
                  segments: const [
                    ButtonSegment(
                      value: StepType.tap,
                      label: Text('Bấm'),
                      icon: Icon(Icons.touch_app, size: 16),
                    ),
                    ButtonSegment(
                      value: StepType.waitColor,
                      label: Text('Chờ màu'),
                      icon: Icon(Icons.colorize, size: 16),
                    ),
                  ],
                  selected: {addMode},
                  onSelectionChanged: (v) => setState(() => addMode = v.first),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(info, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Expanded(
              child: shot == null
                  ? Center(
                      child: Text(
                        'Chưa có ảnh',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, box) {
                        final s = shot!;
                        final scale =
                            (box.maxWidth / s.w) < (box.maxHeight / s.h)
                            ? box.maxWidth / s.w
                            : box.maxHeight / s.h;
                        final w = s.w * scale, h = s.h * scale;
                        return Center(
                          child: SizedBox(
                            width: w,
                            height: h,
                            child: GestureDetector(
                              onTapDown: running
                                  ? null
                                  : (d) => _addAt(
                                      (d.localPosition.dx / scale).round(),
                                      (d.localPosition.dy / scale).round(),
                                    ),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: RawImage(
                                      image: s.image,
                                      fit: BoxFit.fill,
                                    ),
                                  ),
                                  for (var i = 0; i < steps.length; i++)
                                    if (steps[i].type != StepType.wait)
                                      Positioned(
                                        left: steps[i].x * scale - 11,
                                        top: steps[i].y * scale - 11,
                                        child: IgnorePointer(
                                          child: CircleAvatar(
                                            radius: 11,
                                            backgroundColor:
                                                steps[i].type == StepType.tap
                                                ? (i == currentStep
                                                      ? Colors.green
                                                      : Colors.redAccent)
                                                : Colors.orange,
                                            child: Text(
                                              '${i + 1}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _controlPane(ColorScheme cs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Các bước (${steps.length})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      SizedBox(
                        width: 130,
                        child: TextField(
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Chờ sau bấm (ms)',
                            border: OutlineInputBorder(),
                          ),
                          controller: delayCtl,
                          onChanged: (v) =>
                              newDelay = int.tryParse(v) ?? newDelay,
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: running ? null : _addWait,
                        icon: const Icon(Icons.timer, size: 16),
                        label: const Text('Thêm chờ'),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: running || steps.isEmpty
                            ? null
                            : () => setState(steps.clear),
                        child: const Text('Xóa hết'),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: steps.isEmpty
                        ? Center(
                            child: Text(
                              'Chụp màn hình phụ rồi bấm vào ảnh theo đúng thứ tự thao tác trong một vòng.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        : ReorderableListView(
                            buildDefaultDragHandles: !running,
                            onReorder: (a, b) {
                              if (running) return;
                              setState(() {
                                if (b > a) b--;
                                steps.insert(b, steps.removeAt(a));
                              });
                            },
                            children: [
                              for (var i = 0; i < steps.length; i++)
                                ListTile(
                                  key: ValueKey(steps[i]),
                                  dense: true,
                                  selected: i == currentStep,
                                  leading: CircleAvatar(
                                    radius: 12,
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  title: Text(steps[i].describe()),
                                  onTap: running ? null : () => _editStep(i),
                                  trailing: running
                                      ? null
                                      : Padding(
                                          padding: const EdgeInsets.only(
                                            right: 28,
                                          ),
                                          child: IconButton(
                                            icon: const Icon(
                                              Icons.close,
                                              size: 16,
                                            ),
                                            onPressed: () => setState(
                                              () => steps.removeAt(i),
                                            ),
                                          ),
                                        ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 120,
                      child: TextField(
                        enabled: !running,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Số vòng (0 = vô hạn)',
                          border: OutlineInputBorder(),
                        ),
                        controller: loopsCtl,
                        onChanged: (v) => loops = int.tryParse(v) ?? loops,
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (running)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: cs.error,
                        ),
                        onPressed: () => setState(() => stopFlag = true),
                        icon: const Icon(Icons.stop),
                        label: const Text('Dừng'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: steps.isEmpty || widget.serial == null
                            ? null
                            : _run,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Chạy'),
                      ),
                    const SizedBox(width: 12),
                    if (running)
                      Text(
                        'Vòng $iteration · bước ${currentStep + 1}/${steps.length}',
                      ),
                    const Spacer(),
                    SizedBox(
                      width: 130,
                      child: TextField(
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Tên kịch bản',
                          border: OutlineInputBorder(),
                        ),
                        controller: nameCtl,
                        onChanged: (v) => scriptName = v,
                      ),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton(
                      onPressed: steps.isEmpty ? null : _save,
                      child: const Text('Lưu'),
                    ),
                    const SizedBox(width: 6),
                    PopupMenuButton<String>(
                      tooltip: 'Mở kịch bản',
                      enabled: saved.isNotEmpty && !running,
                      onSelected: _load,
                      itemBuilder: (c) => [
                        for (final n in saved)
                          PopupMenuItem(value: n, child: Text(n)),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          'Mở ▾',
                          style: TextStyle(
                            color: saved.isEmpty ? cs.outline : cs.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 110,
                  child: ListView(
                    children: [
                      for (final l in log)
                        Text(
                          l,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'Menlo',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
