import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Giọng tiếng Việt offline (Piper, chạy bằng sherpa-onnx). Model tải về khi
/// người dùng chọn, lưu trong thư mục app.
class PiperVoice {
  final String id, label, model, onnx;
  final int sid, sizeMb;
  const PiperVoice(
    this.id,
    this.label,
    this.model,
    this.onnx,
    this.sid,
    this.sizeMb,
  );

  String get url =>
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$model.tar.bz2';
}

const _vivos = 'vits-piper-vi_VN-vivos-x_low';
const _vivosOnnx = 'vi_VN-vivos-x_low.onnx';

/// Người đọc trong bộ vivos được chọn theo cao độ đo thử (2 nữ, 2 nam).
const piperVoices = [
  PiperVoice(
    'vais1000',
    'Nữ – VAIS (rõ, chuẩn)',
    'vits-piper-vi_VN-vais1000-medium',
    'vi_VN-vais1000-medium.onnx',
    0,
    67,
  ),
  PiperVoice(
    '25hours',
    'Nữ – 25 Hours (truyền cảm)',
    'vits-piper-vi_VN-25hours_single-low',
    'vi_VN-25hours_single-low.onnx',
    0,
    67,
  ),
  PiperVoice('vivos-13', 'Nữ – Vivos 1', _vivos, _vivosOnnx, 13, 33),
  PiperVoice('vivos-20', 'Nữ – Vivos 2', _vivos, _vivosOnnx, 20, 33),
  PiperVoice('vivos-29', 'Nam – Vivos 1', _vivos, _vivosOnnx, 29, 33),
  PiperVoice('vivos-33', 'Nam – Vivos 2', _vivos, _vivosOnnx, 33, 33),
];

PiperVoice? piperVoiceById(String? id) {
  for (final v in piperVoices) {
    if (v.id == id) return v;
  }
  return null;
}

Future<Directory> _root() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/piper');

Future<String> modelDir(PiperVoice v) async =>
    '${(await _root()).path}/${v.model}';

Future<bool> isDownloaded(PiperVoice v) async =>
    File('${await modelDir(v)}/${v.onnx}').exists();

/// Tải + giải nén model; [onProgress] nhận 0..1 (giải nén báo 1).
Future<void> downloadVoice(
  PiperVoice v, {
  void Function(double)? onProgress,
}) async {
  final root = await _root();
  await root.create(recursive: true);
  final tmp = File('${root.path}/${v.model}.tar.bz2');
  final client = http.Client();
  try {
    final res = await client.send(http.Request('GET', Uri.parse(v.url)));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final total = res.contentLength ?? v.sizeMb * 1024 * 1024;
    final sink = tmp.openWrite();
    var got = 0;
    await for (final chunk in res.stream) {
      sink.add(chunk);
      got += chunk.length;
      onProgress?.call((got / total).clamp(0, 0.99));
    }
    await sink.close();
  } finally {
    client.close();
  }
  final rootPath = root.path, tmpPath = tmp.path;
  await Isolate.run(() => extractFileToDisk(tmpPath, rootPath));
  await tmp.delete();
  onProgress?.call(1);
}

Future<void> deleteVoice(PiperVoice v) async {
  final dir = Directory(await modelDir(v));
  if (await dir.exists()) await dir.delete(recursive: true);
}

/// Bộ tổng hợp chạy trong isolate riêng để không đứng giao diện.
class PiperEngine {
  PiperEngine._(this._isolate, this._send, this.voice);

  final Isolate _isolate;
  final SendPort _send;
  final PiperVoice voice;
  int _n = 0;

  static Future<PiperEngine> start(PiperVoice v) async {
    final dir = await modelDir(v);
    final ready = ReceivePort();
    final iso = await Isolate.spawn(_worker, [
      ready.sendPort,
      '$dir/${v.onnx}',
      '$dir/tokens.txt',
      '$dir/espeak-ng-data',
    ]);
    final send = await ready.first as SendPort;
    return PiperEngine._(iso, send, v);
  }

  /// Sinh file wav cho [text], trả về đường dẫn.
  Future<String> synth(String text, {double speed = 1.0}) async {
    final out = '${Directory.systemTemp.path}/piper_${_n++ % 4}.wav';
    final reply = ReceivePort();
    _send.send([text, voice.sid, speed, out, reply.sendPort]);
    final r = await reply.first;
    if (r is String && r.startsWith('ERR:')) throw Exception(r);
    return out;
  }

  void dispose() => _isolate.kill(priority: Isolate.immediate);

  static void _worker(List args) {
    final ready = args[0] as SendPort;
    sherpa.initBindings();
    final tts = sherpa.OfflineTts(
      sherpa.OfflineTtsConfig(
        model: sherpa.OfflineTtsModelConfig(
          vits: sherpa.OfflineTtsVitsModelConfig(
            model: args[1] as String,
            tokens: args[2] as String,
            dataDir: args[3] as String,
          ),
          numThreads: 2,
        ),
      ),
    );
    final port = ReceivePort();
    ready.send(port.sendPort);
    port.listen((m) {
      final msg = m as List;
      final reply = msg[4] as SendPort;
      try {
        final audio = tts.generate(
          text: msg[0] as String,
          sid: msg[1] as int,
          speed: msg[2] as double,
        );
        sherpa.writeWave(
          filename: msg[3] as String,
          samples: audio.samples,
          sampleRate: audio.sampleRate,
        );
        reply.send(msg[3]);
      } catch (e) {
        reply.send('ERR:$e');
      }
    });
  }
}

/// Phát lần lượt các câu, sinh trước câu kế tiếp trong lúc đang phát.
class PiperReader {
  PiperReader(this.engine);

  final PiperEngine engine;
  final _player = AudioPlayer();
  bool _stopped = false;

  /// [chunks]: (chỉ số đoạn để tô sáng, câu cần đọc).
  Future<void> readAll(
    List<(int, String)> chunks, {
    required double speed,
    required void Function(int part) onPart,
  }) async {
    if (chunks.isEmpty) return;
    Future<String> next = engine.synth(chunks[0].$2, speed: speed);
    for (var i = 0; i < chunks.length; i++) {
      final path = await next;
      if (_stopped) return;
      if (i + 1 < chunks.length) {
        next = engine.synth(chunks[i + 1].$2, speed: speed);
      }
      onPart(chunks[i].$1);
      final done = _player.onPlayerComplete.first;
      await _player.play(DeviceFileSource(path));
      await done;
      if (_stopped) return;
    }
  }

  Future<void> stop() async {
    _stopped = true;
    await _player.stop();
    await _player.dispose();
  }
}

/// Chia đoạn dài thành câu ngắn để sinh nhanh, bắt đầu đọc sớm.
List<String> sentences(String text) {
  final out = <String>[];
  for (final m in RegExp(r'[^.!?;:…]+[.!?;:…]*').allMatches(text)) {
    final s = m[0]!.trim();
    if (s.isEmpty) continue;
    if (out.isNotEmpty && out.last.length < 40) {
      out[out.length - 1] = '${out.last} $s';
    } else {
      out.add(s);
    }
  }
  return out.isEmpty ? [text] : out;
}

PiperEngine? _engine;

/// Dùng lại engine đang chạy nếu cùng model (khởi động model mất 1-2 giây).
Future<PiperEngine> engineFor(PiperVoice v) async {
  final e = _engine;
  if (e != null && e.voice.model == v.model) {
    if (e.voice.sid == v.sid) return e;
    return _engine = PiperEngine._(e._isolate, e._send, v);
  }
  e?.dispose();
  return _engine = await PiperEngine.start(v);
}
