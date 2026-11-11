import 'package:flutter/material.dart';

import '../../app/routes.dart';

/// Một mục trải nghiệm hiển thị ở Trang chủ / Khám phá.
class Experience {
  const Experience({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.route,
    this.image,
    this.icon,
    this.arguments,
  });

  final String eyebrow;
  final String title;
  final String description;
  final String route;
  final String? image;
  final IconData? icon;
  final Object? arguments;

  void open(BuildContext context) => Navigator.pushNamed(context, route, arguments: arguments);
}

/// Danh mục trải nghiệm — câu chữ lấy nguyên từ trang chủ locdaunam.com.
/// Thêm tính năng mới: thêm một dòng ở đây là xuất hiện ở cả Trang chủ lẫn Khám phá.
abstract final class HomeCatalog {
  /// 6 thẻ "Một chút Tết, theo cách của bạn."
  static const featured = [
    Experience(
      eyebrow: 'Nhận điều tốt đẹp',
      title: 'Hái lộc đầu xuân',
      description: 'Một quẻ đầu xuân, một lời nhắc tích cực cho những dự định mới.',
      route: AppRoutes.haiLoc,
      image: 'assets/home/menu_hai_loc.webp',
    ),
    Experience(
      eyebrow: 'Viết một khởi đầu',
      title: 'Khai bút đầu năm',
      description: 'Gửi gắm lời chúc và điều mình mong vào tấm khai bút của riêng bạn.',
      route: AppRoutes.khaiBut,
      image: 'assets/home/menu_khai_but.webp',
    ),
    Experience(
      eyebrow: '23 tháng Chạp',
      title: 'Tiễn Táo về trời',
      description: 'Khám phá phong tục Ông Công, Ông Táo qua trải nghiệm mô phỏng.',
      route: AppRoutes.tienTao,
      image: 'assets/home/menu_tien_tao.webp',
    ),
    Experience(
      eyebrow: 'Ngày lành, tháng mới',
      title: 'Lịch âm hôm nay',
      description: 'Tra ngày âm dương, can chi và lịch theo múi giờ Việt Nam.',
      route: AppRoutes.calendar,
      image: 'assets/home/menu_lich_van_nien.webp',
    ),
    Experience(
      eyebrow: 'Một khoảng suy ngẫm',
      title: 'Tarot online',
      description: 'Đặt câu hỏi, trải ba lá bài và đọc lời luận giải.',
      route: AppRoutes.tarot,
      image: 'assets/home/menu_tarot.webp',
    ),
    Experience(
      eyebrow: 'Niềm vui sum vầy',
      title: 'Trò chơi ngày Tết',
      description: 'Một ván cờ Caro, một lượt Bầu Cua và chút không khí ngày Tết.',
      route: AppRoutes.games,
      image: 'assets/home/menu_tro_choi.webp',
    ),
  ];

  static const ritual = [
    Experience(
      eyebrow: 'Xuân Đinh Mùi',
      title: 'Tết Đinh Mùi 2027',
      description: 'Lịch nghỉ, phong tục và những mốc cần nhớ của Tết Nguyên đán 2027.',
      route: AppRoutes.tet2027,
      icon: Icons.celebration_outlined,
    ),
    Experience(
      eyebrow: 'Luận giải theo năm sinh',
      title: 'Tử vi Bính Ngọ 2026',
      description: 'Xem tổng quan, công danh, tình duyên và sức khoẻ trong năm.',
      route: AppRoutes.tuVi2026,
      image: 'assets/home/menu_tu_vi_ai_art.webp',
    ),
    Experience(
      eyebrow: 'Âm dương đối chiếu',
      title: 'Lịch âm dương 2027',
      description: 'Lịch vạn niên cả năm với ngày lễ, ngày Tết.',
      route: AppRoutes.vanNien,
      arguments: 2027,
      image: 'assets/home/menu_lich_van_nien_art.webp',
    ),
    Experience(
      eyebrow: 'Âm dương đối chiếu',
      title: 'Lịch âm dương 2026',
      description: 'Lịch vạn niên năm Bính Ngọ.',
      route: AppRoutes.vanNien,
      arguments: 2026,
      icon: Icons.calendar_view_month_outlined,
    ),
  ];

  static const play = [
    Experience(
      eyebrow: 'Trí tuệ dân gian',
      title: 'Cờ Caro truyền thống',
      description: 'Năm quân liền hàng — đấu với máy hoặc với bạn bè.',
      route: AppRoutes.caro,
      icon: Icons.grid_on_outlined,
    ),
    Experience(
      eyebrow: 'Vui xuân',
      title: 'Bầu Cua Tôm Cá ngày Tết',
      description: 'Lắc xúc xắc lấy may, chỉ dùng điểm ảo để giải trí.',
      route: AppRoutes.bauCua,
      image: 'assets/home/menu_tro_choi_bau_cua.webp',
    ),
  ];

  /// Nhóm chức năng từ website Tử Vi Đẩu Số & Bát Tự.
  static const tuVi = [
    Experience(
      eyebrow: 'Tử Vi Đẩu Số · Bát Tự',
      title: 'Lập lá số Tử Vi',
      description: 'Lá số 12 cung và Bát Tự (Tứ Trụ) kèm luận giải chi tiết, dễ hiểu.',
      route: AppRoutes.tuVi,
      icon: Icons.auto_awesome_outlined,
    ),
    Experience(
      eyebrow: 'Duyên phận',
      title: 'Bạn đời AI',
      description: 'Phác hoạ chân dung và mức độ hoà hợp với người bạn đời.',
      route: AppRoutes.banDoi,
      icon: Icons.favorite_border,
    ),
    Experience(
      eyebrow: 'Chọn ngày',
      title: 'Ngày tốt',
      description: 'Tra lịch ngày tốt xấu, việc nên làm và nên tránh.',
      route: AppRoutes.ngayTot,
      icon: Icons.event_available_outlined,
    ),
    Experience(
      eyebrow: 'Thành tâm cầu hỏi',
      title: 'Xin xăm',
      description: 'Xin một lá xăm và đọc lời giải theo điều bạn đang băn khoăn.',
      route: AppRoutes.xinXam,
      icon: Icons.temple_buddhist_outlined,
    ),
  ];

  static const info = [
    Experience(
      eyebrow: 'Giao diện · thông tin',
      title: 'Cài đặt',
      description: 'Chọn giao diện sáng hoặc tối.',
      route: AppRoutes.settings,
      icon: Icons.settings_outlined,
    ),
  ];
}
