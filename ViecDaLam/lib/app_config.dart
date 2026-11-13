/// Tên app hiển thị trong giao diện. Đổi ở đây là đủ cho phần Dart;
/// tên dưới icon iOS nằm ở ios/Runner/Info.plist (CFBundleDisplayName).
const String kAppName = 'Việc Của Tôi';

/// Mã định danh app trong file sao lưu (giai đoạn 6).
const String kBackupAppId = 'viec-cua-toi';

/// App Group dùng chung giữa app và widget iOS (phải khớp entitlements).
const String kAppGroupId = 'group.com.hdc.vieccuatoi';

/// "kind" của widget iOS (khớp ViecWidget.swift).
const String kWidgetKind = 'ViecWidget';
