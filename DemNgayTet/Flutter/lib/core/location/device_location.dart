import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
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
  static const _widgets = MethodChannel('dem_ngay_tet/widgets');

  static double lat = defaultLat;
  static double lon = defaultLon;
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
      }
    } catch (_) {}
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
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
      if (moved) {
        try {
          await _widgets.invokeMethod<void>('refresh');
        } catch (_) {}
      }
    } catch (_) {}
  }
}
