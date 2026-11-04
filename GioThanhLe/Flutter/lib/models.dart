import 'dart:convert';

import 'package:flutter/services.dart';

const dayKeys = [
  'chua_nhat',
  'thu_hai',
  'thu_ba',
  'thu_tu',
  'thu_nam',
  'thu_sau',
  'thu_bay',
];

const dayLabels = [
  'Chúa Nhật',
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
];

/// Chỉ số ngày theo [dayKeys] (0 = Chúa Nhật).
int dayIndexOf(DateTime d) => d.weekday % 7;

class Priest {
  final String name, role, since, phone;
  final String? image;

  Priest.fromJson(Map<String, dynamic> j)
    : name = j['ten'] ?? '',
      role = j['vai_tro'] ?? '',
      since = j['tu_nam'] ?? '',
      phone = j['dien_thoai'] ?? '',
      image = j['anh'];
}

class Post {
  final String title, url;

  Post.fromJson(Map<String, dynamic> j)
    : title = j['tieu_de'] ?? '',
      url = j['url'] ?? '';
}

class Parish {
  final int deaneryId;
  final String deanery, name, url, address, patron, phone, founded;
  final String? image;
  final double? lat, lng;
  final String? fullName; // tên đầy đủ (nguồn netdepconggiao)
  final bool exactCoords; // toạ độ đúng vị trí nhà thờ, không phải ước lượng
  final List<List<String>> massTimes; // theo dayKeys
  final List<Priest> priests;
  final List<Post> posts;
  final String searchKey;

  Parish.fromJson(Map<String, dynamic> j)
    : deaneryId = j['giao_hat_id'],
      deanery = j['giao_hat'],
      name = j['giao_xu'],
      url = j['url'],
      address = j['dia_chi'] ?? '',
      patron = j['bon_mang'] ?? '',
      phone = j['dien_thoai'] ?? '',
      founded = j['nam_thanh_lap'] ?? '',
      image = j['anh'],
      lat = (j['lat'] as num?)?.toDouble(),
      lng = (j['lng'] as num?)?.toDouble(),
      fullName = j['ten_day_du'],
      exactCoords =
          j['lat'] != null &&
          (j['toa_do_do_chinh_xac'] ?? 'church') == 'church',
      massTimes = [
        for (final k in dayKeys)
          List<String>.from((j['gio_le'] as Map)[k] ?? const []),
      ],
      priests = [for (final p in j['linh_muc'] ?? []) Priest.fromJson(p)],
      posts = [for (final p in j['bai_viet'] ?? []) Post.fromJson(p)],
      searchKey = normalize(
        '${j['ten_day_du'] ?? ''} ${j['giao_xu']} ${j['dia_chi'] ?? ''}',
      );

  bool get hasSchedule => massTimes.any((d) => d.isNotEmpty);

  String get title => fullName ?? 'Giáo xứ $name';

  /// Giờ lễ kế tiếp trong hôm nay, null nếu đã hết lễ.
  String? nextMassToday(DateTime now) {
    final hm = now.hour * 60 + now.minute;
    for (final t in massTimes[dayIndexOf(now)]) {
      final p = t.split(':');
      if (p.length == 2 &&
          int.tryParse(p[0])! * 60 + int.tryParse(p[1])! >= hm) {
        return t;
      }
    }
    return null;
  }
}

class Diocese {
  final String id, name, region, source;

  Diocese.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      name = j['ten'],
      region = j['khu_vuc'] ?? '',
      source = j['nguon'] ?? '';
}

Future<List<Diocese>> loadDioceses() async {
  final raw = await rootBundle.loadString('assets/giao_phan/index.json');
  return [for (final j in jsonDecode(raw) as List) Diocese.fromJson(j)];
}

final _parishCache = <String, Future<List<Parish>>>{};

Future<List<Parish>> loadParishes(Diocese d) =>
    _parishCache[d.id] ??= rootBundle
        .loadString('assets/giao_phan/${d.id}.json')
        .then(
          (raw) => [
            for (final j in jsonDecode(raw) as List) Parish.fromJson(j),
          ],
        );

const _from =
    'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _to =
    'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

/// Bỏ dấu tiếng Việt để tìm kiếm không phân biệt dấu.
String normalize(String s) {
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = _from.indexOf(c);
    b.write(i >= 0 ? _to[i] : c);
  }
  return b.toString();
}
