/// Mã thời tiết WMO (`weathercode` của Open-Meteo) → emoji và nhãn tiếng Việt.
///
/// Tách khỏi CalendarView để thẻ thời tiết dưới lịch và trang dự báo theo giờ
/// dùng chung đúng một bảng — trước đây bảng này nằm private trong state của
/// CalendarView nên trang mới không dùng lại được.
library;

import '../../../core/location/device_location.dart';

String weatherEmoji(int code) {
  if (code == 0) return '☀️';
  if (code <= 2) return '🌤️';
  if (code <= 3) return '☁️';
  if (code <= 48) return '🌫️';
  if (code <= 57) return '🌦️';
  if (code <= 67) return '🌧️';
  if (code <= 77) return '❄️';
  if (code <= 82) return '🌦️';
  if (code <= 86) return '🌨️';
  if (code <= 99) return '⛈️';
  return '🌡️';
}

String weatherLabel(int code) {
  if (code == 0) return 'Trời quang';
  if (code <= 2) return 'Ít mây';
  if (code <= 3) return 'Nhiều mây';
  if (code <= 48) return 'Sương mù';
  if (code <= 57) return 'Mưa phùn';
  if (code <= 67) return 'Mưa';
  if (code <= 77) return 'Tuyết';
  if (code <= 82) return 'Mưa rào';
  if (code <= 86) return 'Tuyết rào';
  if (code <= 99) return 'Dông';
  return 'Không rõ';
}

/// Toạ độ cho mọi lời gọi Open-Meteo: vị trí máy (xem [DeviceLocation]), mặc định TP.HCM.
double get weatherLat => DeviceLocation.lat;
double get weatherLon => DeviceLocation.lon;
const weatherTz = 'Asia%2FHo_Chi_Minh';
