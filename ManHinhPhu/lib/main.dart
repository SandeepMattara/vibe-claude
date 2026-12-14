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
  Device? device;
  Process? scrcpyProc;
  int? displayId;
  bool starting = false;
  String status = '';
  List<RunningTask> tasks = [];
  List<AppEntry> apps = [];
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
    scrcpyProc?.kill();
    super.dispose();
  }

  Future<void> _poll() async {
    if (polling) return;
    polling = true;
    try {
      final out = await Tools.adbRun(['devices', '-l']);
      Device? found;
      for (final line in LineSplitter.split(out)) {
        if (line.startsWith('List of') ||
            line.startsWith('*') ||
            line.trim().isEmpty)
          continue;
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 2 && parts[1] == 'device') {
          final m = RegExp(r'model:(\S+)').firstMatch(line);
          final brand = (await Tools.adbRun([
            'shell',
            'getprop',
            'ro.product.brand',
          ], serial: parts[0])).trim();
          found = Device(parts[0], '$brand ${m?.group(1) ?? parts[0]}'.trim());
          break;
        }
      }
      if (!mounted) return;
      final changed = found?.serial != device?.serial;
      setState(() => device = found);
      if (found == null) {
        setState(() {
          tasks = [];
          apps = [];
        });
      } else {
        if (changed || apps.isEmpty) await _loadApps();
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
    if (mounted) setState(() => apps = list);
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
        final d = did.firstMatch(line);
        final type = m.group(2);
        if (type == 'home' || type == 'recents') continue;
        list.add(
          RunningTask(
            int.parse(m.group(1)!),
            m.group(3)!,
            d != null ? int.parse(d.group(1)!) : curDisplay,
          ),
        );
      }
    }
    if (mounted) setState(() => tasks = list);
  }

  Future<void> _startDisplay() async {
    final d = device;
    if (d == null || Tools.scrcpy == null) return;
    setState(() {
      starting = true;
      status = 'Đang bật màn hình thứ hai…';
    });
    try {
      final proc = await Process.start(Tools.scrcpy!, [
        '-s',
        d.serial,
        '--new-display=${resolutions[resKey]}',
      ], environment: Tools.env);
      scrcpyProc = proc;
      void onLine(String line) {
        final m = RegExp(r'New display:.*\(id=(\d+)\)').firstMatch(line);
        if (m != null && mounted) {
          setState(() {
            displayId = int.parse(m.group(1)!);
            starting = false;
            status = 'Màn hình thứ hai đang chạy (display ${m.group(1)})';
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
          scrcpyProc = null;
          displayId = null;
          starting = false;
          if (!status.startsWith('ERROR')) status = 'Màn hình thứ hai đã tắt';
        });
      });
    } catch (e) {
      setState(() {
        starting = false;
        status = 'Không chạy được scrcpy: $e';
      });
    }
  }

  void _stopDisplay() {
    scrcpyProc?.kill();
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
    if (mounted && out.trim().isNotEmpty)
      setState(() => status = 'Lệnh chuyển app báo: ${out.trim()}');
    await _loadTasks();
  }

  Future<void> _launchOnPc(AppEntry a) async {
    final d = device;
    final disp = displayId;
    if (d == null || disp == null) return;
    final out = await Tools.adbRun([
      'shell',
      'am',
      'start',
      '--display',
      '$disp',
      '-n',
      a.component,
    ], serial: d.serial);
    if (mounted && out.contains('Error'))
      setState(() => status = 'Không mở được app: ${out.trim()}');
    await Future.delayed(const Duration(milliseconds: 800));
    await _loadTasks();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final missing = Tools.adb == null || Tools.scrcpy == null;
    final onPhone = tasks
        .where(
          (t) => t.displayId == 0 && !t.package.startsWith('com.bbk.launcher'),
        )
        .toList();
    final onPc = tasks
        .where(
          (t) =>
              displayId != null &&
              t.displayId == displayId &&
              !t.package.startsWith('com.bbk.launcher'),
        )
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
                            'Sang máy tính',
                            Icons.arrow_forward,
                            displayId == null
                                ? null
                                : (t) => _move(t, displayId!),
                            empty: 'Không có app nào đang mở',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _panel(
                            'Ứng dụng trên máy tính',
                            onPc,
                            'Về điện thoại',
                            Icons.arrow_back,
                            (t) => _move(t, 0),
                            empty: displayId == null
                                ? 'Chưa bật màn hình thứ hai'
                                : 'Chưa có app nào',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: _appList(filtered)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AutoClickPage(serial: device?.serial),
          ],
        ),
      ),
    );
  }

  Widget _header(ColorScheme cs) {
    final running = displayId != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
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
                  Text(
                    device == null ? 'Chưa thấy điện thoại' : device!.model,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    device == null
                        ? 'Cắm cáp USB, mở khóa máy và bật Gỡ lỗi USB'
                        : (status.isEmpty ? 'Đã kết nối$_brandTip' : status),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!running && !starting)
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
            if (running)
              FilledButton.tonalIcon(
                onPressed: _stopDisplay,
                icon: const Icon(Icons.stop),
                label: const Text('Tắt màn hình phụ'),
              )
            else
              FilledButton.icon(
                onPressed: (device == null || starting || Tools.scrcpy == null)
                    ? null
                    : _startDisplay,
                icon: starting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.monitor),
                label: const Text('Bật màn hình phụ'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _panel(
    String title,
    List<RunningTask> list,
    String actionLabel,
    IconData icon,
    void Function(RunningTask)? onTap, {
    required String empty,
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
                              t.package,
                              style: const TextStyle(fontSize: 11),
                            ),
                            trailing: TextButton.icon(
                              onPressed: onTap == null ? null : () => onTap(t),
                              icon: Icon(icon, size: 16),
                              label: Text(actionLabel),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _appList(List<AppEntry> list) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mở app trên máy tính',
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
                      enabled: displayId != null,
                      onTap: displayId == null ? null : () => _launchOnPc(a),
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
