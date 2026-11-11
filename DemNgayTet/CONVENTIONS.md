# Đếm Ngày Tết — quy ước project

App Flutter gộp hai website của cùng chủ sở hữu:

- **locdaunam.com** — Tết Việt online (đếm ngược, lịch âm, hái lộc, khai bút, tiễn Táo, tarot, tử vi năm, trò chơi, tin tức).
- **tuvi-ai-three.vercel.app** — Tử Vi Đẩu Số & Bát Tự (lá số, luận giải, bạn đời, ngày tốt, xin xăm).

Mục tiêu: **clone y chang nội dung + logic** của web, đổi **theme sang màu vàng**, bố cục chạy tốt trên **iPhone và iPad**.

## Thư mục

```
DemNgayTet/
  Flutter/                 app Flutter (package dem_ngay_tet)
    lib/app/               routes.dart, app_shell.dart
    lib/core/              theme, layout, widgets, api, lunar  (DÙNG CHUNG)
    lib/features/<tên>/    mỗi tính năng một thư mục, tự chứa
    assets/<tên>/          asset của tính năng (đã khai báo sẵn trong pubspec)
  crawler/                 script Python crawl / cập nhật dữ liệu từ web
  data/raw/locdaunam/      bản crawl: pages/*.html, js/*.js (chunk Next.js), css/, chunkmap.json
  data/raw/tuvi/           bản crawl: home.html, *.js (ES module gốc, chưa minify nhiều)
  data/raw/shots/          ảnh chụp màn hình web ở bề rộng mobile (tham chiếu bố cục)
```

`data/raw/locdaunam/chunkmap.json` cho biết chunk JS nào thuộc trang nào.

## Nguyên tắc clone

1. **Dữ liệu** (bài viết, bộ quẻ, bộ bài tarot, câu chúc, ngày lễ…): trích từ bản crawl thành
   file JSON trong `Flutter/assets/<feature>/`, kèm script trong `crawler/` để chạy lại khi web
   cập nhật. Không gõ tay lại dữ liệu vào Dart. Giữ nguyên văn tiếng Việt có dấu.
2. **Logic** (thuật toán lịch, AI cờ caro, luật bầu cua, cách chọn quẻ, payload gọi API…):
   port đúng theo JS gốc — cùng công thức, cùng hằng số, cùng thông báo lỗi. Ghi chú tên chunk
   gốc ở đầu file Dart để sau này đối chiếu.
3. **Ảnh/âm thanh**: tải file gốc từ web (`https://locdaunam.com/<đường dẫn>`) về
   `assets/<feature>/`. Flutter đọc được png/jpg/webp/mp3. Không dùng ảnh từ mạng lúc chạy cho
   tài nguyên tĩnh.
4. **Không có backend**: app không gọi server AI hay API nào. Luận giải (tarot, quẻ, tử vi năm, tử vi ngày) sinh trên máy từ dữ liệu JSON + luật; lá số và lịch ngày tốt tính bằng JS nhúng (`flutter_js`).
5. Mọi tính năng không cần mạng phải **chạy offline**.

## Giao diện

- **Màu**: chỉ dùng `AppColors` (`lib/core/theme/app_colors.dart`). Web gốc dùng đỏ rượu
  `#8b1d1d`/`#792836` làm màu chính → trong app thay bằng `AppColors.primary` (vàng) và chữ
  `AppColors.onPrimary`/`AppColors.ink`. Nền hero đỏ của web → `AppColors.heroGradient`.
  Đỏ (`AppColors.tetRed`) chỉ dùng cho điểm nhấn nhỏ (ngày lễ, dấu triện, cảnh báo).
  Không hardcode `Color(0x...)` trong feature, trừ màu thuộc về hình minh hoạ/bàn chơi.
- **Chữ**: `AppText` (Playfair Display cho tiêu đề, Quicksand cho nội dung).
- **Widget dùng chung** (`lib/core/widgets/app_widgets.dart`): `AppPage`, `PageIntro`,
  `SectionHeader`, `Eyebrow`, `AppCard`, `PrimaryButton`, `GhostButton`, `DisclaimerNote`,
  `ErrorRetry`. Ưu tiên dùng lại thay vì tự vẽ.
- **iPhone + iPad** (`lib/core/layout/responsive.dart`): `Responsive.isTablet/isWide/value`,
  `ContentFrame` (giới hạn bề rộng), `AdaptiveGrid` (lưới tự co cột). Trên iPad không được để
  nội dung kéo giãn hết chiều ngang: form/bài viết dùng cột đọc 720, màn tương tác nên chia
  2 khung (ví dụ bàn chơi bên trái, bảng điều khiển bên phải) khi `Responsive.isWide`.
  Hỗ trợ cả xoay ngang; không dùng kích thước cố định theo điểm ảnh cho bố cục chính.
- Vùng chạm tối thiểu 44pt. Tôn trọng `SafeArea`.
- Ngôn ngữ giao diện: tiếng Việt, giữ nguyên câu chữ của web.

## Cấu trúc một feature

```
lib/features/<tên>/
  <tên>_screen.dart        widget màn hình (tên class đã cố định trong routes.dart)
  data/                    model + loader JSON
  logic/                   thuật toán thuần Dart (không import Flutter) — dễ test
  widgets/                 widget con
```

- Giữ nguyên **tên class, constructor và đường dẫn file** của màn hình đã đăng ký trong
  `lib/app/routes.dart`. Điều hướng bằng `Navigator.pushNamed(context, AppRoutes.xxx)`.
- State: `StatefulWidget` + `ValueNotifier`/`ChangeNotifier`, không thêm thư viện state.
- Lưu cục bộ: `shared_preferences`, key có tiền tố `<feature>.`.
- Package có sẵn: http, shared_preferences, google_fonts, audioplayers, share_plus,
  path_provider, url_launcher, flutter_js, sensors_plus,
  flutter_widget_from_html_core, intl. **Không sửa `pubspec.yaml`** và không chạy
  `flutter pub add` — cần thêm package thì ghi rõ trong báo cáo.
- Comment bằng tiếng Việt, ngắn, giải thích "vì sao".

## Kiểm tra

```
cd Flutter && flutter analyze lib/features/<tên>
```

Phải sạch lỗi và warning. Không chạy `flutter build`/`flutter run` khi nhiều người cùng làm
(tranh chấp thư mục build).
