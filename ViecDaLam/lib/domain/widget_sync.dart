/// Điểm gọi đồng bộ widget sau mỗi thao tác ghi dữ liệu.
/// Giai đoạn 4 sẽ thay bản rỗng bằng bản thật (đọc DB -> payload -> home_widget).
abstract class WidgetSyncService {
  Future<void> sync();
}

class NoopWidgetSyncService implements WidgetSyncService {
  const NoopWidgetSyncService();

  @override
  Future<void> sync() async {}
}
