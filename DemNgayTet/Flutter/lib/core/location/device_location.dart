import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Toạ độ dùng cho thời tiết: vị trí máy (gần đúng) nếu được cấp quyền, nếu không thì TP.HCM.
///
/// Lưu vào SharedPreferences dạng chuỗi (`weather.lat` / `weather.lon`) để widget
/// màn hình chính (Kotlin) đọc được — double của Flutter bị mã hoá kèm tiền tố.
abstract final class DeviceLocation {
  static const defaultLat = 10.8231;
  static const defaultLon = 106.6297;
  static const _latKey = 'weather.lat';
  static const _lonKey = 'weather.lon';
  static const _placeKey = 'weather.place_v3';
  static const _placeTagKey = 'weather.place_tag_v3';
  static const defaultPlace = 'Hồ Chí Minh';
  static const _widgets = MethodChannel('dem_ngay_tet/widgets');

  static double lat = defaultLat;
  static double lon = defaultLon;

  /// Tên nơi đang lấy thời tiết, ví dụ "Hồ Chí Minh, Phường Phú Thọ Hòa".
  static String place = defaultPlace;
  static Future<void>? _resolving;

  /// Xin quyền (lần đầu) rồi lấy vị trí; gọi nhiều lần chỉ chạy một lần mỗi phiên.
  static Future<void> resolve() => _resolving ??= _resolve();

  static Future<void> _resolve() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final sLat = double.tryParse(prefs.getString(_latKey) ?? '');
      final sLon = double.tryParse(prefs.getString(_lonKey) ?? '');
      if (sLat != null && sLon != null) {
        lat = sLat;
        lon = sLon;
        place = prefs.getString(_placeKey) ?? defaultPlace;
      }
    } catch (_) {}
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var perm = await Geolocator.checkPermission();
      // Chụp ảnh App Store (--dart-define=SCREENSHOT=true): không bật hộp hỏi quyền đè lên ảnh.
      if (perm == LocationPermission.denied && !const bool.fromEnvironment('SCREENSHOT')) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 10)),
          );
      final moved = (pos.latitude - lat).abs() > 0.01 || (pos.longitude - lon).abs() > 0.01;
      lat = pos.latitude;
      lon = pos.longitude;
      await prefs?.setString(_latKey, lat.toStringAsFixed(4));
      await prefs?.setString(_lonKey, lon.toStringAsFixed(4));
      await _resolvePlace(prefs);
      if (moved) {
        try {
          await _widgets.invokeMethod<void>('refresh');
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Toạ độ → "Tỉnh/thành, Phường/xã". Lưu kèm nhãn toạ độ (~1 km) để không tra lại mỗi lần mở app.
  static Future<void> _resolvePlace(SharedPreferences? prefs) async {
    final tag = '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}';
    final cached = prefs?.getString(_placeKey);
    if (cached != null && prefs?.getString(_placeTagKey) == tag) {
      place = cached;
      return;
    }
    String clean(String? v) => (v ?? '')
        .replaceFirst(RegExp(r'^(Thành phố|Thành Phố|TP\.?|Tỉnh)\s+'), '')
        .trim();
    var city = '';
    var district = '';
    try {
      await setLocaleIdentifier('vi_VN');
      final marks = await placemarkFromCoordinates(lat, lon);
      if (marks.isNotEmpty) {
        final m = marks.first;
        city = clean(m.administrativeArea);
        district = clean(m.subAdministrativeArea);
      }
    } catch (_) {}
    // Geocoder của máy thường thiếu cấp quận/phường (VN bỏ cấp quận từ 7/2025) → tra
    // OpenStreetMap (Nominatim). Chỉ gọi khi đổi chỗ ~1 km nhờ cache theo [tag].
    if (district.isEmpty) {
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
          'lat': '$lat',
          'lon': '$lon',
          'format': 'jsonv2',
          'zoom': '16',
          'accept-language': 'vi',
        });
        final res = await http
            .get(uri, headers: {'User-Agent': 'SapTet/1.0 (com.hdc.saptet)'})
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final addr = (jsonDecode(utf8.decode(res.bodyBytes)) as Map)['address'] as Map? ?? const {};
          String? pick(List<String> keys) {
            for (final k in keys) {
              final v = addr[k];
              if (v is String && v.trim().isNotEmpty) return v;
            }
            return null;
          }
          district = clean(pick(['city_district', 'suburb', 'county', 'town', 'village', 'quarter']));
          if (city.isEmpty) city = clean(pick(['city', 'state', 'province']));
        }
      } catch (_) {}
    }
    // Cấp 1 (tỉnh/thành) trước, cấp 2 (phường/xã) sau.
    final parts = <String>[
      if (city.isNotEmpty) city,
      if (district.isNotEmpty && district != city) district,
    ];
    if (parts.isEmpty) return;
    place = parts.join(', ');
    await prefs?.setString(_placeKey, place);
    await prefs?.setString(_placeTagKey, tag);
  }
}
