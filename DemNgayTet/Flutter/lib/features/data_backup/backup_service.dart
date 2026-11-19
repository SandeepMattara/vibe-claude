import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/calendar/event_source.dart';
import '../../core/db/app_database.dart';
import '../calendar/data/task_store.dart';

/// Sao lưu / khôi phục toàn bộ dữ liệu người dùng nhập dưới dạng một file JSON.
class BackupService {
  BackupService._();

  static const version = 1;
  static const autoFileName = 'saptet_backup.json';

  static Future<Map<String, dynamic>> build() async {
    await TaskStore.instance.load();
    return {
      'version': version,
      'exportedAt': DateTime.now().toIso8601String(),
      'tasks': TaskStore.instance.all.map((t) => t.toJson()).toList(),
      ...await AppDatabase.instance.exportAll(),
    };
  }

  static Future<Uint8List> _bytes() async =>
      Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(await build())));

  static String defaultFileName() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'saptet_backup_${n.year}${two(n.month)}${two(n.day)}.json';
  }

  /// Ghi bản mới nhất vào thư mục Documents của app (thấy được trong app Tệp trên iOS).
  static Future<File?> writeAutoBackup() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/$autoFileName');
      await f.writeAsBytes(await _bytes(), flush: true);
      return f;
    } catch (_) {
      return null;
    }
  }

  /// Hộp thoại lưu file của hệ điều hành; null nếu người dùng huỷ.
  static Future<Uri?> exportToFile() async =>
      FilePicker.saveFile(fileName: defaultFileName(), bytes: await _bytes(), mimeType: 'application/json');

  static Future<void> share({dynamic origin}) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${defaultFileName()}');
    await f.writeAsBytes(await _bytes(), flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/json')],
      sharePositionOrigin: origin,
    ));
  }

  /// Chọn file và đọc nội dung; null nếu huỷ. Ném [FormatException] nếu không phải bản sao lưu.
  static Future<BackupData?> pick() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    final raw = utf8.decode(await files.first.readAsBytes());
    return BackupData.parse(raw);
  }

  static Future<void> restore(BackupData data, {required bool replace}) async {
    await AppDatabase.instance.importAll(data.json, replace: replace);
    final store = TaskStore.instance;
    await store.load();
    if (replace) {
      for (final t in List.of(store.all)) {
        await store.remove(t.id);
      }
    }
    for (final t in data.tasks) {
      if (!replace) await store.remove(t.id);
      await store.add(t);
    }
    await writeAutoBackup();
    CalendarData.notify();
  }
}

class BackupData {
  BackupData._(this.json, this.tasks);

  final Map<String, dynamic> json;
  final List<CalendarTask> tasks;

  int count(String key) => (json[key] as List?)?.length ?? 0;
  int get persons => count('persons');
  int get familyEvents => count('familyEvents');
  int get ledger => count('ledger');

  static BackupData parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> || decoded['version'] is! int) {
      throw const FormatException('File không phải bản sao lưu Sắp Tết');
    }
    final tasks = <CalendarTask>[];
    for (final t in (decoded['tasks'] as List? ?? const [])) {
      if (t is Map<String, dynamic>) tasks.add(CalendarTask.fromJson(t));
    }
    return BackupData._(decoded, tasks);
  }
}
