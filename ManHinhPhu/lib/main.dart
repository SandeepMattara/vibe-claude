import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'autoclick.dart';

void main() => runApp(const ManHinhPhuApp());

class ManHinhPhuApp extends StatelessWidget {
  const ManHinhPhuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Màn Hình Phụ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF3D5AFE),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

// ───────────────────────── Dịch vụ adb / scrcpy ─────────────────────────

class Device {
  final String serial;
  final String model;
  Device(this.serial, this.model);
}

/// Một màn hình phụ (scrcpy virtual display) đang chạy.
class VDisplay {
  final String serial;
  final int id;
  final int pid;
  final String label;
  final Process proc;
  int w = 0, h = 0;
  VDisplay(this.serial, this.id, this.pid, this.label, this.proc);
}

class RunningTask {
  final int taskId;
  final String package;
  final int displayId;
  RunningTask(this.taskId, this.package, this.displayId);
}

class AppEntry {
  final String package;
  final String component; // package/activity
  AppEntry(this.package, this.component);
}

String prettyName(String pkg) {
  final parts = pkg.split('.');
  var last = parts.last;
  if ((last == 'root' || last == 'app' || last == 'android') &&
      parts.length > 1) {
    last = parts[parts.length - 2];
  }
  if (last.isEmpty) return pkg;
  return last[0].toUpperCase() + last.substring(1);
}

class Tools {
  static String? adb;
  static String? scrcpy;

  static String? _find(String name, List<String> candidates) {
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return null;
  }

  static void locate() {
    final home = Platform.environment['HOME'] ?? '';
    adb = _find('adb', [
      '$home/Library/Android/sdk/platform-tools/adb',
      '/opt/homebrew/bin/adb',
      '/usr/local/bin/adb',
    ]);
    scrcpy = _find('scrcpy', [
      '/opt/homebrew/bin/scrcpy',
      '/usr/local/bin/scrcpy',
    ]);
  }

  static Map<String, String> get env {
    final e = Map<String, String>.from(Platform.environment);
    final extra = <String>[];
    if (adb != null) extra.add(File(adb!).parent.path);
    extra.addAll(['/opt/homebrew/bin', '/usr/local/bin']);
    e['PATH'] = '${extra.join(':')}:${e['PATH'] ?? ''}';
    return e;
  }

  static Future<String> adbRun(List<String> args, {String? serial}) async {
    if (adb == null) return '';
    final full = [
      if (serial != null) ...['-s', serial],
      ...args,
    ];
    try {
      final r = await Process.run(
        adb!,
        full,
        environment: env,
      ).timeout(const Duration(seconds: 10));
      return '${r.stdout}${r.stderr}';
    } catch (_) {
      return '';
    }
  }
}

// ───────────────────────── Giao diện ─────────────────────────

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Device> devices = [];
  String? selSerial;
  final displays = <VDisplay>[]; // mọi màn hình phụ đang chạy (mọi máy)
  final _counter = <String, int>{}; // đếm số thứ tự màn hình phụ theo máy
  final _names = <String, String>{};
  int starting = 0;
  final _screenOff = <String>{}; // máy đang tắt màn hình vật lý
  String status = '';
  List<RunningTask> tasks = [];
  List<AppEntry> apps = [];
  String appsFor = '';
  String search = '';
  Timer? timer;
  bool polling = false;

  final resolutions = const {
    'Ngang 1920×1080': '1920x1080/280',
    'Ngang 2560×1440': '2560x1440/320',
    'Ngang 1280×720': '1280x720/240',
    'Dọc 1080×1920': '1080x1920/280',
  };
  String resKey = 'Ngang 1920×1080';

  Device? get device {
    for (final d in devices) {
      if (d.serial == selSerial) return d;
    }
    return null;
  }

  /// Màn hình phụ của máy đang chọn.
  List<VDisplay> get myDisplays =>
      displays.where((d) => d.serial == selSerial).toList();

  @override
  void initState() {
    super.initState();
    Tools.locate();
    _poll();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final d in displays) {
      d.proc.kill();
    }
    super.dispose();
  }

  Future<String> _nameOf(String serial, String model) async {
    final cached = _names[serial];
    if (cached != null) return cached;
    String name;
    if (serial.startsWith('emulator-')) {
      name = 'Máy ảo ($serial)';
    } else {
      final brand = (await Tools.adbRun([
        'shell',
        'getprop',
        'ro.product.brand',
      ], serial: serial)).trim();
      name = '$brand $model'.trim();
    }
    _names[serial] = name;
    return name;
  }

  Future<void> _poll() async {
    if (polling) return;
    polling = true;
    try {
      final out = await Tools.adbRun(['devices', '-l']);
      final list = <Device>[];
      for (final line in LineSplitter.split(out)) {
        if (line.startsWith('List of') ||
            line.startsWith('*') ||
            line.trim().isEmpty) {
          continue;
        }
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 2 && parts[1] == 'device') {
          final m = RegExp(r'model:(\S+)').firstMatch(line);
          list.add(
            Device(parts[0], await _nameOf(parts[0], m?.group(1) ?? parts[0])),
          );
        }
      }
      if (!mounted) return;
      final before = selSerial;
      setState(() {
        devices = list;
        if (!list.any((d) => d.serial == selSerial)) {
          selSerial = list.isEmpty ? null : list.first.serial;
        }
      });
      if (device == null) {
        setState(() {
          tasks = [];
          apps = [];
          appsFor = '';
        });
      } else {
        if (before != selSerial || appsFor != selSerial) await _loadApps();
        await _loadTasks();
      }
    } finally {
      polling = false;
    }
  }

  String get _brandTip {
    final m = (device?.model ?? '').toLowerCase();
    if (m.contains('poco') || m.contains('xiaomi') || m.contains('redmi')) {
      return '. Máy Xiaomi/POCO: bật thêm "Gỡ lỗi USB (cài đặt bảo mật)" nếu chuột không điều khiển được';
    }
    return '';
  }

  Future<void> _selectDevice(String serial) async {
    setState(() {
      selSerial = serial;
      tasks = [];
      apps = [];
      appsFor = '';
      status = '';
    });
    await _loadApps();
    await _loadTasks();
  }

  Future<void> _loadApps() async {
    final d = device;
    if (d == null) return;
    final out = await Tools.adbRun([
      'shell',
      'cmd',
      'package',
      'query-activities',
      '--brief',
      '-a',
      'android.intent.action.MAIN',
      '-c',
      'android.intent.category.LAUNCHER',
    ], serial: d.serial);
    final list = <AppEntry>[];
    final seen = <String>{};
    for (final line in LineSplitter.split(out)) {
      final t = line.trim();
      final m = RegExp(r'^([\w.]+)/([\w.$]+)$').firstMatch(t);
      if (m != null && seen.add(m.group(1)!)) {
        list.add(AppEntry(m.group(1)!, t));
      }
    }
    list.sort(
      (a, b) => prettyName(
        a.package,
      ).toLowerCase().compareTo(prettyName(b.package).toLowerCase()),
    );
    if (mounted && d.serial == selSerial) {
      setState(() {
        apps = list;
        appsFor = d.serial;
      });
    }
  }

  Future<void> _loadTasks() async {
    final d = device;
    if (d == null) return;
    final out = await Tools.adbRun([
      'shell',
      'dumpsys',
      'activity',
      'activities',
    ], serial: d.serial);
    // Mỗi hãng in khác nhau: display lấy từ dòng "Display #N" (POCO) hoặc "displayId=N" (vivo).
    final head = RegExp(r'^Display #(\d+)');
    final re = RegExp(
      r'^  \* Task\{\S+ #(\d+) (?:type=(\w+) )?[^}]*?A=\d+:([\w.]+)',
    );
    final did = RegExp(r'displayId=(\d+)');
    final list = <RunningTask>[];
    var curDisplay = 0;
    for (final line in LineSplitter.split(out)) {
      final h = head.firstMatch(line);
      if (h != null) {
        curDisplay = int.parse(h.group(1)!);
        continue;
      }
      final m = re.firstMatch(line);
      if (m != null) {
        final dd = did.firstMatch(line);
        final type = m.group(2);
        if (type == 'home' || type == 'recents') continue;
        list.add(
          RunningTask(
            int.parse(m.group(1)!),
            m.group(3)!,
            dd != null ? int.parse(dd.group(1)!) : curDisplay,
          ),
        );
      }
    }
    if (mounted && d.serial == selSerial) setState(() => tasks = list);
  }

  Future<void> _startDisplay() async {
    final d = device;
    if (d == null || Tools.scrcpy == null) return;
    final n = (_counter[d.serial] ?? 0) + 1;
    _counter[d.serial] = n;
    final label = 'Màn hình $n';
    setState(() {
      starting++;
      status = 'Đang bật $label…';
    });
    try {
      final proc = await Process.start(Tools.scrcpy!, [
        '-s',
        d.serial,
        '--window-title=$label · ${d.model}',
        '--new-display=${resolutions[resKey]}',
      ], environment: Tools.env);
      var registered = false;
      void onLine(String line) {
        final m = RegExp(
          r'New display:\s*(\d+)x(\d+).*\(id=(\d+)\)',
        ).firstMatch(line);
        if (m != null && mounted && !registered) {
          registered = true;
          final v =
              VDisplay(d.serial, int.parse(m.group(3)!), proc.pid, label, proc)
                ..w = int.parse(m.group(1)!)
                ..h = int.parse(m.group(2)!);
          setState(() {
            displays.add(v);
            starting--;
            status = '$label đang chạy (display ${v.id})';
          });
        }
        if (line.contains('ERROR') && mounted) setState(() => status = line);
      }

      proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(onLine);
      proc.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(onLine);
      proc.exitCode.then((_) {
        if (!mounted) return;
        setState(() {
          displays.removeWhere((x) => x.pid == proc.pid);
          if (!registered) starting--;
          if (_screenOff.contains(d.serial) &&
              !displays.any((x) => x.serial == d.serial)) {
            _screenOff.remove(d.serial);
            Tools.adbRun([
              'shell',
              'cmd',
              'display',
              'power-reset',
              '0',
            ], serial: d.serial);
          }
          if (!status.startsWith('ERROR')) status = '$label đã tắt';
        });
      });
    } catch (e) {
      setState(() {
        starting--;
        status = 'Không chạy được scrcpy: $e';
      });
    }
  }

  /// Tắt/bật màn hình vật lý của điện thoại; màn hình phụ vẫn chạy bình thường.
  Future<void> _toggleScreen() async {
    final d = device;
    if (d == null) return;
    final off = _screenOff.contains(d.serial);
    await Tools.adbRun([
      'shell',
      'cmd',
      'display',
      off ? 'power-reset' : 'power-off',
      '0',
    ], serial: d.serial);
    if (!mounted) return;
    setState(() {
      off ? _screenOff.remove(d.serial) : _screenOff.add(d.serial);
      status = off
          ? 'Đã bật lại màn hình điện thoại'
          : 'Đã tắt màn hình điện thoại (game trên màn hình phụ vẫn chạy)';
    });
  }

  void _stopDisplay(VDisplay v) => v.proc.kill();

  void _stopAll() {
    for (final v in myDisplays) {
      v.proc.kill();
    }
  }

  Future<void> _move(RunningTask t, int toDisplay) async {
    final d = device;
    if (d == null) return;
    final out = await Tools.adbRun([
      'shell',
      'am',
      'display',
      'move-stack',
      '${t.taskId}',
      '$toDisplay',
    ], serial: d.serial);
    if (mounted && out.trim().isNotEmpty) {
      setState(() => status = 'Lệnh chuyển app báo: ${out.trim()}');
    }
    await _loadTasks();
  }

  Future<void> _launchOn(AppEntry a, VDisplay v) async {
    final d = device;
    if (d == null) return;
    final out = await Tools.adbRun([
      'shell',
      'am',
      'start',
      '--display',
      '${v.id}',
      '-n',
      a.component,
    ], serial: d.serial);
    if (mounted && out.contains('Error')) {
      setState(() => status = 'Không mở được app: ${out.trim()}');
    }
    await Future.delayed(const Duration(milliseconds: 800));
    await _loadTasks();
  }

  String _labelOf(int displayId) {
    for (final v in myDisplays) {
      if (v.id == displayId) return v.label;
    }
    return displayId == 0 ? 'Điện thoại' : 'Display $displayId';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final missing = Tools.adb == null || Tools.scrcpy == null;
    final mine = myDisplays;
    final ids = mine.map((v) => v.id).toSet();
    bool notLauncher(RunningTask t) =>
        !t.package.startsWith('com.bbk.launcher');
    final onPhone = tasks
        .where((t) => t.displayId == 0 && notLauncher(t))
        .toList();
    final onPc = tasks
        .where((t) => ids.contains(t.displayId) && notLauncher(t))
        .toList();
    final filtered = apps
        .where(
          (a) =>
              search.isEmpty ||
              prettyName(
                a.package,
              ).toLowerCase().contains(search.toLowerCase()) ||
              a.package.contains(search.toLowerCase()),
        )
        .toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Màn Hình Phụ'),
          backgroundColor: cs.surfaceContainer,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.monitor), text: 'Màn hình phụ'),
              Tab(icon: Icon(Icons.touch_app), text: 'Auto click'),
            ],
          ),
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (missing)
                    Card(
                      color: cs.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Thiếu công cụ: ${Tools.adb == null ? 'adb ' : ''}${Tools.scrcpy == null ? 'scrcpy (brew install scrcpy)' : ''}',
                        ),
                      ),
                    ),
                  _header(cs),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _panel(
                            'Ứng dụng trên điện thoại',
                            onPhone,
                            (t) => _moveMenu(t, [for (final v in mine) v]),
                            empty: 'Không có app nào đang mở',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _panel(
                            'Ứng dụng trên màn hình phụ',
                            onPc,
                            (t) => _moveMenu(t, [
                              for (final v in mine)
                                if (v.id != t.displayId) v,
                            ], backToPhone: true),
                            showDisplay: true,
                            empty: mine.isEmpty
                                ? 'Chưa bật màn hình phụ'
                                : 'Chưa có app nào',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: _appList(filtered, mine)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AutoClickPage(
              serial: device?.serial,
              displays: [for (final v in mine) (v.id, v.label)],
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(ColorScheme cs) {
    final mine = myDisplays;
    final canAdd = device != null && Tools.scrcpy != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  device == null ? Icons.usb_off : Icons.smartphone,
                  color: device == null ? cs.error : cs.primary,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (devices.length > 1)
                        DropdownButton<String>(
                          value: selSerial,
                          isDense: true,
                          underline: const SizedBox(),
                          items: [
                            for (final d in devices)
                              DropdownMenuItem(
                                value: d.serial,
                                child: Text(
                                  d.model,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ),
                          ],
                          onChanged: (v) => v == null ? null : _selectDevice(v),
                        )
                      else
                        Text(
                          device == null
                              ? 'Chưa thấy điện thoại'
                              : device!.model,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      Text(
                        device == null
                            ? 'Cắm cáp USB, mở khóa máy và bật Gỡ lỗi USB'
                            : (status.isEmpty
                                  ? (devices.length > 1
                                        ? 'Đang có ${devices.length} máy kết nối — chọn máy cần dùng ở trên'
                                        : 'Đã kết nối$_brandTip')
                                  : status),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                DropdownButton<String>(
                  value: resKey,
                  underline: const SizedBox(),
                  items: [
                    for (final k in resolutions.keys)
                      DropdownMenuItem(value: k, child: Text(k)),
                  ],
                  onChanged: (v) => setState(() => resKey = v!),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: (!canAdd || starting > 0) ? null : _startDisplay,
                  icon: starting > 0
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_to_queue),
                  label: Text(
                    mine.isEmpty ? 'Bật màn hình phụ' : 'Thêm màn hình phụ',
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: device == null ? null : _toggleScreen,
                  icon: Icon(
                    _screenOff.contains(selSerial)
                        ? Icons.light_mode
                        : Icons.mobile_off,
                    size: 18,
                  ),
                  label: Text(
                    _screenOff.contains(selSerial)
                        ? 'Bật màn hình điện thoại'
                        : 'Tắt màn hình điện thoại',
                  ),
                ),
                if (mine.length > 1) ...[
                  const SizedBox(width: 8),
                  TextButton(onPressed: _stopAll, child: const Text('Tắt hết')),
                ],
              ],
            ),
            if (mine.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final v in mine)
                    InputChip(
                      avatar: const Icon(Icons.monitor, size: 16),
                      label: Text(
                        '${v.label} · ${v.w}×${v.h} · display ${v.id}',
                      ),
                      onDeleted: () => _stopDisplay(v),
                      deleteButtonTooltipMessage: 'Tắt màn hình này',
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Nút đưa app sang một màn hình khác (hoặc về điện thoại).
  Widget _moveMenu(
    RunningTask t,
    List<VDisplay> targets, {
    bool backToPhone = false,
  }) {
    if (!backToPhone && targets.length == 1) {
      return TextButton.icon(
        onPressed: () => _move(t, targets.first.id),
        icon: const Icon(Icons.arrow_forward, size: 16),
        label: Text('Sang ${targets.first.label}'),
      );
    }
    final disabled = targets.isEmpty && !backToPhone;
    return PopupMenuButton<int>(
      enabled: !disabled,
      tooltip: 'Chuyển app sang…',
      onSelected: (id) => _move(t, id),
      itemBuilder: (c) => [
        if (backToPhone)
          const PopupMenuItem(value: 0, child: Text('Về điện thoại')),
        for (final v in targets)
          PopupMenuItem(value: v.id, child: Text('Sang ${v.label}')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          backToPhone ? 'Chuyển ▾' : 'Sang màn hình ▾',
          style: TextStyle(
            color: disabled
                ? Theme.of(context).colorScheme.outline
                : Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }

  Widget _panel(
    String title,
    List<RunningTask> list,
    Widget Function(RunningTask) action, {
    required String empty,
    bool showDisplay = false,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const Divider(),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text(
                        empty,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    )
                  : ListView(
                      children: [
                        for (final t in list)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(prettyName(t.package)),
                            subtitle: Text(
                              showDisplay
                                  ? '${_labelOf(t.displayId)} · ${t.package}'
                                  : t.package,
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: action(t),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _appList(List<AppEntry> list, List<VDisplay> mine) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mở app trên màn hình phụ',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            TextField(
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 18),
                hintText: 'Tìm app…',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => search = v),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView(
                children: [
                  for (final a in list)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(prettyName(a.package)),
                      subtitle: Text(
                        a.package,
                        style: const TextStyle(fontSize: 11),
                      ),
                      enabled: mine.isNotEmpty,
                      onTap: mine.length == 1
                          ? () => _launchOn(a, mine.first)
                          : null,
                      trailing: mine.length > 1
                          ? PopupMenuButton<VDisplay>(
                              tooltip: 'Mở trên…',
                              onSelected: (v) => _launchOn(a, v),
                              itemBuilder: (c) => [
                                for (final v in mine)
                                  PopupMenuItem(
                                    value: v,
                                    child: Text('Mở trên ${v.label}'),
                                  ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Text(
                                  'Mở ▾',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                ),
                              ),
                            )
                          : null,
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
