import 'dart:developer' as dev;
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Kho ảnh. DB chỉ lưu đường dẫn tương đối `photos/tên-file`.
abstract class PhotoStore {
  static const folder = 'photos';

  /// Copy ảnh vừa chụp/chọn vào kho, trả về đường dẫn tương đối.
  /// [sourcePath] là đường dẫn file (iOS) hoặc blob URL (web).
  Future<String> importFile(String sourcePath, {String? fileName});

  /// Đọc nội dung ảnh; null nếu không còn.
  Future<Uint8List?> readBytes(String relativePath);

  /// Xóa ảnh; ảnh đã mất thì bỏ qua.
  Future<void> delete(String? relativePath);

  Future<void> deleteAll(Iterable<String> paths) async {
    for (final p in paths) {
      await delete(p);
    }
  }

  static String newName(String sourcePath) =>
      '${const Uuid().v4()}${_extension(sourcePath)}';

  static String _extension(String path) {
    if (path.startsWith('blob:')) return '.jpg';
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot < path.lastIndexOf('/')) return '.jpg';
    return path.substring(dot).toLowerCase();
  }
}

/// iOS/Android: ảnh nằm trong `documents/photos` vì đường dẫn tuyệt đối của
/// container iOS có thể đổi sau mỗi lần cập nhật app.
class FilePhotoStore extends PhotoStore {
  FilePhotoStore({Future<Directory> Function()? baseDir})
    : _baseDir = baseDir ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _baseDir;
  Directory? _base;

  Future<Directory> base() async => _base ??= await _baseDir();

  Future<File> resolve(String relativePath) async =>
      File('${(await base()).path}/$relativePath');

  @override
  Future<String> importFile(String sourcePath, {String? fileName}) async {
    final dir = Directory('${(await base()).path}/${PhotoStore.folder}');
    await dir.create(recursive: true);
    final name = fileName ?? PhotoStore.newName(sourcePath);
    await File(sourcePath).copy('${dir.path}/$name');
    return '${PhotoStore.folder}/$name';
  }

  @override
  Future<Uint8List?> readBytes(String relativePath) async {
    final f = await resolve(relativePath);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> delete(String? relativePath) async {
    if (relativePath == null) return;
    try {
      final f = await resolve(relativePath);
      if (await f.exists()) await f.delete();
    } catch (e) {
      dev.log('Không xóa được ảnh $relativePath', error: e, name: 'photo');
    }
  }
}

/// Web: không có hệ thống file, lưu bytes ảnh vào bảng riêng trong SQLite
/// (bảng ngoài schema drift, tự tạo khi cần).
class DbPhotoStore extends PhotoStore {
  DbPhotoStore(this._db);

  final GeneratedDatabase _db;
  Future<void>? _ready;

  Future<void> _ensureTable() => _ready ??= _db.customStatement(
    'CREATE TABLE IF NOT EXISTS web_photos '
    '(path TEXT NOT NULL PRIMARY KEY, bytes BLOB NOT NULL)',
  );

  @override
  Future<String> importFile(String sourcePath, {String? fileName}) async {
    await _ensureTable();
    final bytes = await XFile(sourcePath).readAsBytes();
    final path =
        '${PhotoStore.folder}/${fileName ?? PhotoStore.newName(sourcePath)}';
    await _db.customStatement(
      'INSERT OR REPLACE INTO web_photos (path, bytes) VALUES (?, ?)',
      [path, bytes],
    );
    return path;
  }

  @override
  Future<Uint8List?> readBytes(String relativePath) async {
    await _ensureTable();
    final row = await _db
        .customSelect(
          'SELECT bytes FROM web_photos WHERE path = ?',
          variables: [Variable.withString(relativePath)],
        )
        .getSingleOrNull();
    return row?.read<Uint8List>('bytes');
  }

  @override
  Future<void> delete(String? relativePath) async {
    if (relativePath == null) return;
    try {
      await _ensureTable();
      await _db.customStatement('DELETE FROM web_photos WHERE path = ?', [
        relativePath,
      ]);
    } catch (e) {
      dev.log('Không xóa được ảnh $relativePath', error: e, name: 'photo');
    }
  }
}
