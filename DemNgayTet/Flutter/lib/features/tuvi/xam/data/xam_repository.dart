import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'xam_models.dart';

/// Nạp kho xăm từ asset. Mỗi bộ ~1,3 MB nên chỉ đọc khi cần và giữ lại trong RAM.
class XamRepository {
  XamRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static final XamRepository instance = XamRepository();

  final AssetBundle _bundle;
  Future<XamMeta>? _meta;
  final Map<XamSystem, Future<List<XamStick>>> _sticks = {};

  Future<XamMeta> meta() => _meta ??= _bundle
      .loadString('assets/tuvi/xam_meta.json')
      .then((s) => XamMeta.fromJson(jsonDecode(s) as Map<String, dynamic>));

  Future<List<XamStick>> sticks(XamSystem system) => _sticks[system] ??= _bundle
      .loadString('assets/tuvi/xam_${system.key}.json')
      .then((s) => ((jsonDecode(s) as Map<String, dynamic>)['sticks'] as List)
          .map((e) => XamStick.fromJson(e as Map<String, dynamic>))
          .toList(growable: false));

  /// `fortuneById` của fortune-draw.js — cùng thông báo lỗi.
  Future<XamStick> byId(int id, XamSystem system) async {
    if (id < 1 || id > 100) throw const FormatException('Số quẻ phải từ 1 đến 100.');
    return (await sticks(system))[id - 1];
  }
}

class XamMeta {
  XamMeta.fromJson(Map<String, dynamic> j)
      : intents = [
          for (final e in (j['intents'] as Map<String, dynamic>).entries)
            XamIntent(
              key: e.key,
              label: (e.value as Map)['label'] as String,
              guide: (e.value as Map)['guide'] as String,
              reportLabel: (e.value as Map)['reportLabel'] as String,
            ),
        ],
        index = {
          for (final e in (j['index'] as Map<String, dynamic>).entries)
            XamSystem.fromKey(e.key): [
              for (final x in e.value as List)
                XamIndexEntry(
                  id: (x as Map)['id'] as int,
                  title: x['title'] as String,
                  titleHan: x['titleHan'] as String,
                  grade: x['grade'] as String,
                  summary: x['summary'] as String,
                ),
            ],
        };

  final List<XamIntent> intents;
  final Map<XamSystem, List<XamIndexEntry>> index;

  XamIntent intent(String key) => intents.firstWhere((i) => i.key == key, orElse: () => intents.first);
}
