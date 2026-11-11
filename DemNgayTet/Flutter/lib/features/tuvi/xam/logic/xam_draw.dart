// Port từ fortune-draw.js (`uniformStick`) và phần nhịp nghi thức trong
// utilities-ui.js (`shake`, `motionHandler`) của tuvi-ai-three.vercel.app.
import 'dart:math';

/// Rút một số 1..100 phân bố đều bằng bộ sinh số an toàn.
///
/// Giống web: lấy một Uint32, loại các giá trị ≥ floor(2^32/100)*100 để không lệch
/// (rejection sampling), thử tối đa 1000 lần.
int uniformStick([Random? random]) {
  final Random rng;
  try {
    rng = random ?? Random.secure();
  } on UnsupportedError {
    throw StateError('Trình duyệt chưa hỗ trợ bộ lấy số ngẫu nhiên an toàn.');
  }
  const span = 4294967296; // 2^32
  const limit = (span ~/ 100) * 100;
  for (var n = 0; n < 1000; n++) {
    // nextInt chỉ nhận max ≤ 2^32 → ghép hai nửa 16 bit để ra đúng một Uint32.
    final value = (rng.nextInt(1 << 16) << 16) | rng.nextInt(1 << 16);
    if (value < limit) return value % 100 + 1;
  }
  throw StateError('Chưa lấy được quẻ, hãy thử lại.');
}

/// Hằng số nhịp nghi thức — đúng theo `shake()` của web.
abstract final class XamRitual {
  /// Ống lắc 6 nhịp × 650 ms.
  static const shakeCycle = Duration(milliseconds: 650);
  static const shakeCycles = 6;
  static const shake = Duration(milliseconds: 650 * 6);

  /// Bó que nảy 325 ms mỗi nhịp.
  static const bounceCycle = Duration(milliseconds: 325);

  /// Que rơi rồi nằm yên trước khi báo quẻ.
  static const fall = Duration(milliseconds: 1750);

  /// Ngưỡng |Δ gia tốc kể cả trọng lực| giữa hai mẫu liên tiếp (m/s²).
  static const motionThreshold = 16.0;

  /// Keyframe xoay ống (độ) và tịnh tiến (px trên ống rộng ~150px của web).
  static const rigAngles = [0.0, -13.0, 14.0, -11.0, 12.0, 0.0];
  static const rigDx = [0.0, -11.0, 12.0, -9.0, 10.0, 0.0];
  static const rigDy = [0.0, -3.0, -8.0, 2.0, -5.0, 0.0];

  /// Keyframe nảy của bó que (px).
  static const bounce = [0.0, -20.0, 2.0, -10.0, 0.0];

  /// Phát hiện một cú lắc: so mẫu gia tốc hiện tại với mẫu trước.
  static bool isShake(List<double>? last, List<double> now) {
    if (last == null) return false;
    var sum = 0.0;
    for (var i = 0; i < 3; i++) {
      sum += (now[i] - last[i]) * (now[i] - last[i]);
    }
    return sqrt(sum) > motionThreshold;
  }
}

/// Các câu trạng thái của web (utilities-ui.js / home.html), giữ nguyên văn.
abstract final class XamTexts {
  static const idle =
      'Nghĩ về điều đang băn khoăn, rồi bấm lắc ống quẻ. Không cần cung cấp câu hỏi hay thông tin riêng.';
  static const systemChanged = 'Đã đổi bộ xăm. Bấm lắc để rút một quẻ trong đúng bộ vừa chọn.';
  static const shaking = 'Đang lắc ống quẻ…';
  static const falling = 'Ống đã lắc xong · Một que đang rơi xuống…';
  static const motionOn = 'Cầm chắc điện thoại và lắc nhẹ. Sau một lượt, cảm biến sẽ tự tắt.';
  static const motionUnsupported = 'Thiết bị chưa hỗ trợ cảm biến ở trang này; hãy dùng nút Lắc và rút quẻ.';
  static const btnShake = 'Lắc và rút một quẻ';
  static const btnMotion = 'Bật lắc bằng điện thoại';
  static const btnMotionAgain = 'Bật lại lắc bằng điện thoại';
  static const btnMotionActive = 'Đang bật cảm biến · Bấm để tắt';
  static const reduceMotion = 'Giảm chuyển động của hiệu ứng';
  static const noteGuanyin =
      'Quan Âm theo bản Hồng Kông của Hoa Nhân Miếu Vũ Ủy Viên Hội. Cùng số nhưng bài thơ hoặc hạng có thể khác bộ xăm tại chùa bạn đến.';
  static const noteGuigu =
      'Quỷ Cốc Lưỡng Đầu Kiềm: 100 mục theo cặp can. Rút ngẫu nhiên là cách chiêm nghiệm hiện đại; không tự xếp hạng Thượng, Trung, Hạ.';
  static const scopeNote =
      'Mỗi quẻ có lời giải chung; các ví dụ về công việc và tình cảm nằm trong phần áp dụng bên dưới.';
  static const optionGuanyin = 'Quan Âm · 100 xăm Thượng – Trung – Hạ';
  static const optionGuigu = 'Quỷ Cốc · 100 tượng thơ';
  static const methodTitle = 'Về bộ quẻ và cách rút';
  static const method = [
    'Quan Âm dùng đúng số, thơ và hạng của bản công bố tại Hồng Kông; các dị bản ở chùa khác có thể khác nhau. Hạ không phải lời kết tội, Thượng không bảo đảm mọi việc thuận. Bản dịch nghĩa và lời luận tiếng Việt do website biên soạn. Không đại diện hay được chùa ủy quyền.',
    'Quỷ Cốc Lưỡng Đầu Kiềm nguyên dùng cặp can năm và can giờ để tra 100 mục. Trò rút que này là cách chiêm nghiệm hiện đại từ 100 mục ấy, không phải nghi thức lắc quẻ được xác nhận trong sách gốc. Số 1–100 là thứ tự cặp can của website.',
    'Mỗi lượt rút ngẫu nhiên một mục, không dùng lá số để đổi kết quả và không xếp hạng thượng/hạ nếu bản nguồn không ghi. Thơ cổ có dị bản; lời giải tiếng Việt là phần biên soạn mới.',
    'Nút bấm dùng được khi thiết bị không có cảm biến. Hiệu ứng giảm theo cài đặt giảm chuyển động của thiết bị.',
  ];
  static const methodLinkLabel = 'Xem giới thiệu phương pháp Lưỡng Đầu Kiềm ↗';
  static const methodLink = 'https://www.ncc.com.tw/books/goods.php?id=7418';
  static const welcomeTitle = 'Lắng lại trước một lựa chọn';
  static const welcomeBody =
      'Một que rơi, một bài thơ để đọc chậm. Hãy đặt lời giải cạnh điều bạn đang trải qua và chọn một việc mình có thể chủ động làm.';
  static const welcomeNote =
      'Đây là trải nghiệm văn hóa và chiêm nghiệm. Kết quả ngẫu nhiên không xác nhận sự kiện tương lai.';

  static String landed(int id, String title, {required bool reduced}) =>
      '${reduced ? 'Đang dùng chế độ giảm chuyển động. ' : ''}Đã rút quẻ $id: $title. Lời giải ở ngay dưới ống quẻ.';
}
