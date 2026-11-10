import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Nhà thờ do người dùng tự thêm (chưa có trong dữ liệu), lưu trong máy.
/// Dùng chung định dạng JSON với dữ liệu giáo phận; url = `custom:<id>`.
class CustomChurches extends ChangeNotifier {
  CustomChurches._();
  static final instance = CustomChurches._();

  static const dioceseName = 'Nhà thờ bạn đã thêm';

  final List<Map<String, dynamic>> _items = [];
  List<Parish>? _parishes;
  bool _loaded = false;

  static bool isCustom(Parish p) => p.url.startsWith('custom:');

  Future<Directory> _dir() async {
    final d = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/my_churches',
    );
    await d.create(recursive: true);
    return d;
  }

  Future<File> _file() async => File('${(await _dir()).path}/churches.json');

  Future<List<Parish>> load() async {
    if (!_loaded) {
      final f = await _file();
      if (await f.exists()) {
        _items.addAll(
          List<Map<String, dynamic>>.from(jsonDecode(await f.readAsString())),
        );
      }
      _loaded = true;
    }
    return _parishes ??= [for (final j in _items) Parish.fromJson(j)];
  }

  Future<void> _save() async {
    await (await _file()).writeAsString(jsonEncode(_items));
    _parishes = null;
    notifyListeners();
  }

  /// Chép ảnh vào thư mục app (ảnh tạm của image_picker có thể bị xoá).
  Future<String> keepImage(String path) async {
    final ext = path.contains('.')
        ? path.substring(path.lastIndexOf('.'))
        : '.jpg';
    final out =
        '${(await _dir()).path}/${DateTime.now().millisecondsSinceEpoch}$ext';
    await File(path).copy(out);
    return out;
  }

  /// Thêm mới hoặc cập nhật (cùng [id]).
  Future<Parish> save({
    String? id,
    required String name,
    required String address,
    double? lat,
    double? lng,
    String? image,
    required List<List<String>> massTimes,
    String note = '',
  }) async {
    await load();
    id ??= DateTime.now().millisecondsSinceEpoch.toString();
    final j = <String, dynamic>{
      'giao_hat_id': 0,
      'giao_hat': '',
      'giao_xu': name,
      'ten_day_du': name,
      'url': 'custom:$id',
      'dia_chi': address,
      'bon_mang': '',
      'dien_thoai': '',
      'nam_thanh_lap': '',
      'ghi_chu': note,
      'anh': image,
      'lat': lat,
      'lng': lng,
      'gio_le': {
        for (var d = 0; d < dayKeys.length; d++)
          dayKeys[d]: (massTimes[d].toList()..sort()),
      },
    };
    final i = _items.indexWhere((x) => x['url'] == j['url']);
    if (i >= 0) {
      _items[i] = j;
    } else {
      _items.add(j);
    }
    await _save();
    return Parish.fromJson(j);
  }

  Future<void> delete(Parish p) async {
    await load();
    _items.removeWhere((x) => x['url'] == p.url);
    if (p.image != null && !p.image!.startsWith('http')) {
      final f = File(p.image!);
      if (await f.exists()) await f.delete();
    }
    await _save();
  }
}
