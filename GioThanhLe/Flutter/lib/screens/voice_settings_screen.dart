import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../piper_tts.dart';
import 'loi_chua_screen.dart' show applyVoiceSettings;

const _sample =
    'Lời Chúa là ngọn đèn soi cho con bước, là ánh sáng chỉ đường con đi. '
    'Phúc thay ai có tâm hồn nghèo khó, vì Nước Trời là của họ. '
    'Phúc thay ai hiền lành, vì họ sẽ được Đất Hứa làm gia nghiệp.';

/// Chọn giọng đọc tiếng Việt, tốc độ, cao độ — chỉnh một lần, dùng cho
/// nút đọc to ở Lời Chúa.
class VoiceSettingsScreen extends StatefulWidget {
  const VoiceSettingsScreen({super.key});

  @override
  State<VoiceSettingsScreen> createState() => _VoiceSettingsScreenState();
}

class _VoiceSettingsScreenState extends State<VoiceSettingsScreen> {
  final _tts = FlutterTts();
  SharedPreferences? _prefs;
  List<Map<String, String>> _voices = const [];
  String? _selected;
  double _rate = 0.45, _pitch = 1.0;
  bool _playing = false;
  String _engine = 'system'; // 'system' hoặc id giọng Piper
  final _downloaded = <String>{};
  final _progress = <String, double>{}; // đang tải
  PiperReader? _piper;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = await _tts.getVoices as List? ?? const [];
    final voices = [
      for (final v in raw)
        if (v is Map &&
            '${v['locale']}'
                .toLowerCase()
                .replaceAll('_', '-')
                .startsWith('vi'))
          {'name': '${v['name']}', 'locale': '${v['locale']}'},
    ]..sort((a, b) => a['name']!.compareTo(b['name']!));
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _playing = false);
    });
    for (final v in piperVoices) {
      if (await isDownloaded(v)) _downloaded.add(v.id);
    }
    if (!mounted) return;
    setState(() {
      _engine = prefs.getString('tts:engine') ?? 'system';
      _prefs = prefs;
      _voices = voices;
      _selected = prefs.getString('tts:voice');
      _rate = prefs.getDouble('tts:rate') ?? 0.45;
      _pitch = prefs.getDouble('tts:pitch') ?? 1.0;
    });
  }

  @override
  void dispose() {
    _tts.stop();
    _piper?.stop();
    super.dispose();
  }

  Future<void> _preview() async {
    await _stopAudio();
    setState(() => _playing = true);
    final voice = piperVoiceById(_engine);
    if (voice != null) {
      try {
        final reader = _piper = PiperReader(await engineFor(voice));
        await reader.readAll(
          [for (final s in sentences(_sample)) (0, s)],
          speed: (_rate / 0.45).clamp(0.5, 1.8),
          onPart: (_) {},
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Lỗi giọng đọc: $e')));
        }
      }
      if (mounted && _piper != null) setState(() => _playing = false);
      return;
    }
    await _tts.setLanguage('vi-VN');
    await applyVoiceSettings(_tts);
    await _tts.speak(_sample);
  }

  Future<void> _stopAudio() async {
    await _tts.stop();
    final p = _piper;
    _piper = null;
    await p?.stop();
  }

  Future<void> _stop() async {
    await _stopAudio();
    setState(() => _playing = false);
  }

  Future<void> _useEngine(String engine) async {
    setState(() => _engine = engine);
    await _prefs!.setString('tts:engine', engine);
    await _preview();
  }

  Future<void> _download(PiperVoice v) async {
    setState(() => _progress[v.id] = 0);
    try {
      await downloadVoice(
        v,
        onProgress: (p) {
          if (mounted) setState(() => _progress[v.id] = p);
        },
      );
      // Các giọng cùng model dùng chung file đã tải.
      for (final o in piperVoices) {
        if (o.model == v.model) _downloaded.add(o.id);
      }
      _progress.remove(v.id);
      if (mounted) await _useEngine(v.id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _progress.remove(v.id));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Tải giọng lỗi: $e')));
    }
  }

  Future<void> _delete(PiperVoice v) async {
    await _stop();
    await deleteVoice(v);
    setState(() {
      for (final o in piperVoices) {
        if (o.model == v.model) _downloaded.remove(o.id);
      }
      if (piperVoiceById(_engine)?.model == v.model) _engine = 'system';
    });
    await _prefs!.setString('tts:engine', _engine);
  }

  String _label(String name) => name
      .replaceAll(RegExp(r'^com\.apple\.(voice|ttsbundle)\.[\w.]*?\.'), '')
      .replaceAll('-', ' ');

  /// Mỗi gói model 1 dòng tải; tải xong hiện từng giọng trong gói để chọn.
  List<Widget> _piperTiles() {
    final theme = Theme.of(context);
    final models = <String, List<PiperVoice>>{};
    for (final v in piperVoices) {
      models.putIfAbsent(v.model, () => []).add(v);
    }
    return [
      for (final group in models.values)
        if (group.every((v) => _downloaded.contains(v.id))) ...[
          for (final v in group)
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: v.id,
              title: Text(v.label),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _delete(group.first),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: Text(
                group.length > 1
                    ? 'Xoá gói ${group.length} giọng (${group.first.sizeMb} MB)'
                    : 'Xoá giọng (${group.first.sizeMb} MB)',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
        ] else
          _downloadTile(group),
    ];
  }

  Widget _downloadTile(List<PiperVoice> group) {
    final v = group.first;
    final p = _progress[v.id];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Icon(Icons.cloud_download_outlined),
      ),
      title: Text(
        group.length > 1 ? 'Gói Vivos – ${group.length} giọng' : v.label,
      ),
      subtitle: p == null
          ? Text(
              group.length > 1
                  ? '${group.map((g) => g.label.split(' – ').last).join(', ')} · ${v.sizeMb} MB'
                  : '${v.sizeMb} MB',
            )
          : LinearProgressIndicator(value: p >= 0.99 ? null : p),
      trailing: p == null
          ? TextButton(onPressed: () => _download(v), child: const Text('Tải'))
          : Text(p >= 0.99 ? 'Giải nén…' : '${(p * 100).round()}%'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefs = _prefs;
    return Scaffold(
      appBar: AppBar(title: const Text('Giọng đọc')),
      body: prefs == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Bài mẫu', style: theme.textTheme.labelLarge),
                        const SizedBox(height: 8),
                        Text(
                          _sample,
                          style: GoogleFonts.notoSerif(
                            fontSize: 16,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _playing ? _stop : _preview,
                          icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
                          label: Text(_playing ? 'Dừng' : 'Nghe thử'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Giọng của máy', style: theme.textTheme.titleMedium),
                if (_voices.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Máy chưa có giọng tiếng Việt nào. Hãy tải thêm trong '
                      'Cài đặt của máy.',
                    ),
                  ),
                RadioGroup<String>(
                  groupValue: _engine == 'system' ? _selected : null,
                  onChanged: (v) async {
                    final voice = _voices.firstWhere((x) => x['name'] == v);
                    setState(() => _selected = v);
                    await prefs.setString('tts:voice', voice['name']!);
                    await prefs.setString('tts:locale', voice['locale']!);
                    await _useEngine('system');
                  },
                  child: Column(
                    children: [
                      for (final v in _voices)
                        RadioListTile<String>(
                          contentPadding: EdgeInsets.zero,
                          value: v['name']!,
                          title: Text(_label(v['name']!)),
                          subtitle: Text(v['locale']!),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 32),
                Text(
                  'Giọng tải thêm (offline)',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Tải một lần, đọc không cần mạng.',
                  style: theme.textTheme.bodySmall,
                ),
                RadioGroup<String>(
                  groupValue: _engine,
                  onChanged: (v) => _useEngine(v!),
                  child: Column(children: _piperTiles()),
                ),
                const Divider(height: 32),
                Text('Tốc độ: ${(_rate / 0.5).toStringAsFixed(1)}x'),
                Slider(
                  value: _rate,
                  min: 0.2,
                  max: 0.8,
                  divisions: 12,
                  onChanged: (v) => setState(() => _rate = v),
                  onChangeEnd: (v) async {
                    await prefs.setDouble('tts:rate', v);
                    await _preview();
                  },
                ),
                Text('Cao độ: ${_pitch.toStringAsFixed(1)}'),
                Slider(
                  value: _pitch,
                  min: 0.7,
                  max: 1.3,
                  divisions: 6,
                  onChanged: (v) => setState(() => _pitch = v),
                  onChangeEnd: (v) async {
                    await prefs.setDouble('tts:pitch', v);
                    await _preview();
                  },
                ),
              ],
            ),
    );
  }
}
