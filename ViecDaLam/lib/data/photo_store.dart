import 'dart:developer' as dev;
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Ảnh nằm trong <documents>/photos. DB chỉ lưu "photos/<tên file>" vì
/// đường dẫn tuyệt đối của container iOS có thể đổi sau mỗi lần cập nhật app.
class PhotoStore {
  PhotoStore({Future<Directory> Function()? baseDir})
      : _baseDir = baseDir ?? getApplicationDocumentsDirectory;

  static const folder = 'photos';

  final Future<Directory> Function() _baseDir;
  Directory? _base;

  Future<Directory> base() async => _base ??= await _baseDir();

  Future<File> resolve(String relativePath) async =>
      File('${(await base()).path}/$relativePath');

  /// Copy ảnh vừa chụp/chọn vào kho, trả về đường dẫn tương đối.
  Future<String> importFile(String sourcePath, {String? fileName}) async {
    final dir = Directory('${(await base()).path}/$folder');
    await dir.create(recursive: true);
    final ext = _extension(sourcePath);
    final name = fileName ?? '${const Uuid().v4()}$ext';
    await File(sourcePath).copy('${dir.path}/$name');
    return '$folder/$name';
  }

  /// Xóa file; file đã mất thì bỏ qua.
  Future<void> delete(String? relativePath) async {
    if (relativePath == null) return;
    try {
      final f = await resolve(relativePath);
      if (await f.exists()) await f.delete();
    } catch (e) {
      dev.log('Không xóa được ảnh $relativePath', error: e, name: 'photo');
    }
  }

  Future<void> deleteAll(Iterable<String> paths) async {
    for (final p in paths) {
      await delete(p);
    }
  }

  static String _extension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot < path.lastIndexOf('/')) return '.jpg';
    return path.substring(dot).toLowerCase();
  }
}
