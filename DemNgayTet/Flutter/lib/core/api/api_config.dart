/// Địa chỉ website gốc. App chạy hoàn toàn trên thiết bị: không gọi backend AI
/// hay API tính lá số — chỉ dùng các địa chỉ này để mở web / chia sẻ liên kết
/// và (tuỳ chọn) làm mới danh sách bài viết.
abstract final class ApiConfig {
  static const siteUrl = 'https://locdaunam.com';
  static const tuviSiteUrl = 'https://tuvi-ai-three.vercel.app';
}
