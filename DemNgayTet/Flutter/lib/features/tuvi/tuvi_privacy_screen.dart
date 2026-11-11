import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/tuvi_session.dart';
import 'widgets/tuvi_widgets.dart';

/// "Quyền riêng tư & tải báo cáo" (home.html `#privacy`), viết lại cho app: mọi phép tính chạy trên
/// máy, không có máy chủ, không gửi dữ liệu cho dịch vụ AI nào.
class TuViPrivacyScreen extends StatelessWidget {
  const TuViPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = TuViSession.instance;
    return AppPage(title: 'Quyền riêng tư', reading: true, children: [
      const PageIntro(
        eyebrow: 'Không tài khoản • Tính ngay trên máy',
        title: 'Quyền riêng tư & tải báo cáo',
        description: 'Khách tự giữ bản sao kết quả của mình.',
      ),
      const SizedBox(height: 18),
      TuViPanel(title: 'Dữ liệu nào được xử lý?', children: [
        for (final p in const [
          'Ngày, giờ sinh, giới tính và loại lịch chỉ dùng để tính lá số NGAY TRÊN THIẾT BỊ (iztro 2.6.5 và lunar-javascript 1.7.7 chạy trong app). Không có yêu cầu nào gửi các thông tin này qua mạng.',
          'Bài luận được tạo bằng dữ liệu và quy tắc gốc của website Tử Vi AI, cũng chạy trên máy. App không dùng dịch vụ AI hay chatbot nào và không gửi câu hỏi, bài luận hoặc lá số cho bên thứ ba.',
          'Tên và nơi sinh chỉ dùng để hiển thị trên màn hình và trong tệp bạn chủ động xuất.',
          'Không có đăng ký, đăng nhập hay cookie phân tích. Đóng app sẽ xóa lá số đang xem và nhóm thành viên đã thêm.',
        ])
          ReadingParagraph(p),
      ]),
      const SizedBox(height: 16),
      TuViPanel(title: 'App lưu gì trên máy này?', children: [
        const ReadingParagraph(
            'Khác với website (không lưu gì), app ghi nhớ lần nhập gần nhất và các hồ sơ ngày sinh bạn bấm lưu để lần sau đỡ phải nhập lại. Dữ liệu này nằm trong bộ nhớ riêng của app trên máy bạn, không đồng bộ đi đâu.'),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: GhostButton(
            label: 'Xóa hồ sơ đã lưu trên máy',
            icon: Icons.delete_outline,
            onPressed: () async {
              await session.clearStored();
              if (context.mounted) tuviToast(context, 'Đã xóa hồ sơ đã lưu.');
            },
          ),
        ),
      ]),
      const SizedBox(height: 16),
      TuViPanel(title: 'Bạn có thể tải những gì?', children: [
        for (final p in const [
          'Ảnh PNG: lá số Tử Vi 12 cung (trang Lá số).',
          'TXT: toàn bộ phần luận giải, thông tin sinh, Bát Tự, các sao và cơ sở luận.',
          'JSON: dữ liệu lá số và mã đối chiếu để kiểm tra kết quả khi xem lại.',
        ])
          ReadingParagraph(p),
        Text('Tệp được mở bằng bảng Chia sẻ của máy; bạn chọn nơi lưu hoặc người nhận.', style: AppText.caption),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: GhostButton(
            label: 'Xóa kết quả đang hiển thị',
            icon: Icons.restart_alt,
            onPressed: () {
              session.clearSession();
              tuviToast(context, 'Đã xóa kết quả đang hiển thị.');
            },
          ),
        ),
      ]),
      const SizedBox(height: 16),
      const DisclaimerNote('Di sản văn hóa truyền thống • Công cụ tham khảo, không phải kết luận khoa học về số phận hoặc tuổi thọ.'),
    ]);
  }
}
