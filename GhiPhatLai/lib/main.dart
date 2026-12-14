import 'package:flutter/material.dart';

import 'model.dart';

void main() => runApp(const GhiPhatLaiApp());

class GhiPhatLaiApp extends StatelessWidget {
  const GhiPhatLaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ghi & Phát Lại',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFE53935),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final model = AppModel();

  @override
  void dispose() {
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ghi & Phát Lại'),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.fiber_manual_record), text: 'Record'),
              Tab(icon: Icon(Icons.play_arrow), text: 'Replay'),
            ],
          ),
        ),
        body: ListenableBuilder(
          listenable: model,
          builder: (context, _) => Column(
            children: [
              _StatusBar(model: model),
              Expanded(
                child: TabBarView(
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    RecordTab(model: model),
                    ReplayTab(model: model),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  final AppModel model;
  const _StatusBar({required this.model});

  Widget _chip(BuildContext c, bool ok, String text) {
    final cs = Theme.of(c).colorScheme;
    return Chip(
      avatar: Icon(
        ok ? Icons.check_circle : Icons.error_outline,
        size: 18,
        color: ok ? Colors.green : cs.error,
      ),
      label: Text(text),
      visualDensity: VisualDensity.compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          _chip(
            context,
            model.serial != null,
            model.serial != null
                ? 'Máy: ${model.deviceName}'
                : 'Chưa thấy điện thoại',
          ),
          const SizedBox(width: 8),
          _chip(
            context,
            model.displayId != null,
            model.displayId != null
                ? 'Màn hình phụ ${model.dispW}×${model.dispH} (display ${model.displayId})'
                : 'Chưa có màn hình phụ',
          ),
          const SizedBox(width: 8),
          _chip(
            context,
            model.window != null,
            model.window != null
                ? 'Thấy cửa sổ scrcpy'
                : 'Không thấy cửa sổ scrcpy',
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Record ─────────────────────────

class RecordTab extends StatefulWidget {
  final AppModel model;
  const RecordTab({super.key, required this.model});

  @override
  State<RecordTab> createState() => _RecordTabState();
}

class _RecordTabState extends State<RecordTab> {
  final nameCtl = TextEditingController(text: 'ban-ghi-1');

  @override
  void dispose() {
    nameCtl.dispose();
    super.dispose();
  }

  Future<void> _editGap(int i) async {
    final m = widget.model;
    final cur = m.current[i].tMs - (i == 0 ? 0 : m.current[i - 1].tMs);
    final ctl = TextEditingController(text: '$cur');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Khoảng chờ trước bước ${i + 1} (ms)'),
        content: TextField(controller: ctl, autofocus: true),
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
    if (ok == true) m.setGap(i, int.tryParse(ctl.text) ?? cur);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.model;
    final cs = Theme.of(context).colorScheme;
    final list = m.current;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!m.recording)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: cs.error),
                  onPressed: m.ready && !m.playing ? m.startRecording : null,
                  icon: const Icon(Icons.fiber_manual_record),
                  label: Text(list.isEmpty ? 'Bắt đầu ghi' : 'Ghi lại từ đầu'),
                )
              else
                FilledButton.icon(
                  onPressed: m.stopRecording,
                  icon: const Icon(Icons.stop),
                  label: const Text('Dừng ghi'),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  m.recording
                      ? '● Đang ghi… thao tác chuột trong cửa sổ scrcpy. Bấm ngoài cửa sổ đó sẽ bị bỏ qua.'
                      : (m.ready
                            ? 'Bấm "Bắt đầu ghi", rồi thao tác chuột trong cửa sổ game.'
                            : 'Cần: cắm điện thoại, bật màn hình phụ bằng app Màn Hình Phụ và để cửa sổ game hiện trên màn hình.'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: m.recording ? cs.error : null,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Các bước đã ghi (${list.length})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const Spacer(),
                        if (list.isNotEmpty && !m.recording)
                          Text(
                            'Tổng ${(m.current.last.tMs / 1000).toStringAsFixed(1)} s',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                    const Divider(),
                    Expanded(
                      child: list.isEmpty
                          ? Center(
                              child: Text(
                                'Chưa có bước nào',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            )
                          : ListView.builder(
                              itemCount: list.length,
                              itemBuilder: (c, i) {
                                final gap =
                                    list[i].tMs -
                                    (i == 0 ? 0 : list[i - 1].tMs);
                                return ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    radius: 12,
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  title: Text(list[i].describe()),
                                  subtitle: Text(
                                    i == 0
                                        ? 'Bước đầu'
                                        : 'Chờ $gap ms sau bước trước',
                                  ),
                                  onTap: m.recording || i == 0
                                      ? null
                                      : () => _editGap(i),
                                  trailing: m.recording
                                      ? null
                                      : IconButton(
                                          icon: const Icon(
                                            Icons.close,
                                            size: 16,
                                          ),
                                          onPressed: () => m.removeAct(i),
                                        ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 200,
                child: TextField(
                  controller: nameCtl,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Tên bản ghi',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: list.isEmpty || m.recording
                    ? null
                    : () => m.save(nameCtl.text),
                icon: const Icon(Icons.save, size: 18),
                label: const Text('Lưu'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: list.isEmpty || m.recording ? null : m.clearCurrent,
                child: const Text('Xóa hết'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Replay ─────────────────────────

class ReplayTab extends StatefulWidget {
  final AppModel model;
  const ReplayTab({super.key, required this.model});

  @override
  State<ReplayTab> createState() => _ReplayTabState();
}

class _ReplayTabState extends State<ReplayTab> {
  static const _currentKey = '⏺ Bản vừa ghi (chưa lưu)';
  String? selected;
  final loopsCtl = TextEditingController(text: '1');
  final gapCtl = TextEditingController(text: '1000');
  double speed = 1;

  @override
  void dispose() {
    loopsCtl.dispose();
    gapCtl.dispose();
    super.dispose();
  }

  Future<void> _start({bool forever = false}) async {
    final m = widget.model;
    Recording? rec;
    if (selected == _currentKey) {
      rec = Recording('ban-vua-ghi', m.dispW, m.dispH, m.current);
    } else if (selected != null) {
      rec = await m.load(selected!);
    }
    if (rec == null) return;
    m.play(
      rec,
      loops: forever ? 0 : (int.tryParse(loopsCtl.text) ?? 1),
      speed: speed,
      gapMs: int.tryParse(gapCtl.text) ?? 1000,
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.model;
    final cs = Theme.of(context).colorScheme;
    final options = [if (m.current.isNotEmpty) _currentKey, ...m.saved];
    if (selected != null && !options.contains(selected)) selected = null;
    selected ??= options.isEmpty ? null : options.first;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 260,
                        child: DropdownButtonFormField<String>(
                          initialValue: selected,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Bản ghi',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final o in options)
                              DropdownMenuItem(value: o, child: Text(o)),
                          ],
                          onChanged: m.playing
                              ? null
                              : (v) => setState(() => selected = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (selected != null && selected != _currentKey)
                        IconButton(
                          tooltip: 'Xóa bản ghi này',
                          onPressed: m.playing
                              ? null
                              : () => m.delete(selected!),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: loopsCtl,
                          enabled: !m.playing,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Số vòng (0 = vô hạn)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 120,
                        child: TextField(
                          controller: gapCtl,
                          enabled: !m.playing,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Nghỉ giữa vòng (ms)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DropdownButton<double>(
                        value: speed,
                        underline: const SizedBox(),
                        items: const [
                          DropdownMenuItem(value: 0.5, child: Text('x0.5')),
                          DropdownMenuItem(value: 1.0, child: Text('x1')),
                          DropdownMenuItem(value: 1.5, child: Text('x1.5')),
                          DropdownMenuItem(value: 2.0, child: Text('x2')),
                        ],
                        onChanged: m.playing
                            ? null
                            : (v) => setState(() => speed = v!),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (m.playing)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: cs.error,
                          ),
                          onPressed: m.stopPlay,
                          icon: const Icon(Icons.stop),
                          label: const Text('Dừng'),
                        )
                      else
                        FilledButton.icon(
                          onPressed:
                              (m.ready && selected != null && !m.recording)
                              ? _start
                              : null,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Phát lại'),
                        ),
                      if (!m.playing) ...[
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed:
                              (m.ready && selected != null && !m.recording)
                              ? () => _start(forever: true)
                              : null,
                          icon: const Icon(Icons.repeat),
                          label: const Text('Chạy liên tục'),
                        ),
                      ],
                      const SizedBox(width: 16),
                      if (m.playing)
                        Text(
                          'Vòng ${m.playIter} · bước ${m.playStep}/${m.playing_?.acts.length ?? 0}',
                        ),
                      if (!m.playing)
                        Expanded(
                          child: Text(
                            options.isEmpty
                                ? 'Chưa có bản ghi. Sang tab Record để ghi trước.'
                                : 'Replay chỉ gửi lệnh vào điện thoại, không di chuyển chuột trên Mac. Trong lúc phát, đừng bấm chuột vào cửa sổ game.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nhật ký',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const Divider(),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final l in m.log)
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
          ),
        ],
      ),
    );
  }
}
