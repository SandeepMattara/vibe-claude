// Port từ chunk `0x10idr00nxnp.js` (module 53494) của locdaunam.com/tien-tao.
// Thuần Dart, không import Flutter.

/// Các trạng thái của lễ, đúng thứ tự trên web:
/// select → write → offer → incense (đếm 15s) → release → done.
enum TienTaoStep { select, write, offer, incense, release, done }

/// 4 mốc trên thanh tiến trình (incense không có mốc riêng — nằm giữa mốc 3 và 4).
const tienTaoStepperItems = <(TienTaoStep, String)>[
  (TienTaoStep.select, 'Chọn cá'),
  (TienTaoStep.write, 'Sớ Táo'),
  (TienTaoStep.offer, 'Lễ dâng'),
  (TienTaoStep.release, 'Hóa rồng'),
];

/// Thời gian thắp hương (giây), thời gian quay vòng và thời gian hoá rồng — hằng số của web.
const tienTaoIncenseSeconds = 15;
const tienTaoSpinDuration = Duration(seconds: 3);
const tienTaoReleaseDuration = Duration(seconds: 3);

/// Vị trí trên thanh tiến trình: web dùng 2.5 cho bước thắp hương, 4 khi xong.
double tienTaoProgress(TienTaoStep step) {
  if (step == TienTaoStep.incense) return 2.5;
  if (step == TienTaoStep.done) return 4;
  final i = tienTaoStepperItems.indexWhere((e) => e.$1 == step);
  return i == -1 ? 0 : i.toDouble();
}

/// Góc quay mới của vòng quay (độ) để ô [index] dừng dưới kim:
/// `(floor(f/360)+5)*360 + (360 - e*(360/n)) % 360` — luôn quay thêm 5 vòng.
double tienTaoNextRotation(double current, int index, int count) {
  final slice = 360 / count;
  return ((current / 360).floor() + 5) * 360 + (360 - index * slice) % 360;
}

/// Bước kế tiếp khi bấm nút chính (hàm `_` trên web). Trả null nếu chưa đủ điều kiện.
TienTaoStep? tienTaoNextStep(TienTaoStep step, {required bool hasCarp}) {
  return switch (step) {
    TienTaoStep.select => hasCarp ? TienTaoStep.write : null,
    TienTaoStep.write => TienTaoStep.offer,
    TienTaoStep.offer => TienTaoStep.incense,
    TienTaoStep.incense => TienTaoStep.release, // tự chuyển khi đếm về 0
    TienTaoStep.release => TienTaoStep.done, // sau 3s hiệu ứng hoá rồng
    TienTaoStep.done => null,
  };
}
