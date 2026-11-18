import 'package:flutter/material.dart';

import '../features/about/privacy_screen.dart';
import '../features/bloc/bloc_screen.dart';
import '../features/buddhist/buddhist_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/calendar/multi_calendar_screen.dart';
import '../features/catholic/catholic_screen.dart';
import '../features/family/family_screen.dart';
import '../features/calendar/tet_2027_screen.dart';
import '../features/calendar/van_nien_screen.dart';
import '../features/games/bau_cua_screen.dart';
import '../features/games/caro_screen.dart';
import '../features/games/games_screen.dart';
import '../features/hai_loc/hai_loc_screen.dart';
import '../features/khai_but/khai_but_screen.dart';
import '../features/news/news_detail_screen.dart';
import '../features/news/news_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/tarot/tarot_screen.dart';
import '../features/tien_tao/tien_tao_screen.dart';
import '../features/tuvi/ban_doi_screen.dart';
import '../features/tuvi/ngay_tot_screen.dart';
import '../features/tuvi/tuvi_home_screen.dart';
import '../features/tuvi/xin_xam_screen.dart';
import '../features/tuvi_2026/tuvi_2026_screen.dart';

/// Tên route của toàn app. Điều hướng: `Navigator.pushNamed(context, AppRoutes.tarot)`.
///
/// Route có tham số:
/// - [vanNien]: `arguments: 2027` (int năm)
/// - [newsDetail]: `arguments: 'loi-chuc-tet-2027'` (slug bài viết)
abstract final class AppRoutes {
  static const calendar = '/lich-am';
  static const multiCalendar = '/lich-da-nguon';
  static const familyCalendar = '/lich-gia-dinh';
  static const catholicCalendar = '/lich-cong-giao';
  static const buddhistCalendar = '/lich-phat-giao';
  static const vanNien = '/lich-van-nien';
  static const tet2027 = '/tet-2027';
  static const haiLoc = '/hai-loc-dau-xuan';
  static const khaiBut = '/khai-but-dau-nam';
  static const tienTao = '/tien-tao';
  static const tarot = '/tarot';
  static const tuVi2026 = '/tu-vi-2026';
  static const games = '/tro-choi-dan-gian';
  static const caro = '/tro-choi-dan-gian/caro';
  static const bauCua = '/tro-choi-dan-gian/bau-cua';
  static const news = '/tin-tuc';
  static const newsDetail = '/tin-tuc/bai-viet';
  static const settings = '/cai-dat';
  static const privacy = '/chinh-sach-quyen-rieng-tu';
  static const tuVi = '/tu-vi';
  static const xinXam = '/tu-vi/xin-xam';
  static const ngayTot = '/tu-vi/ngay-tot';
  static const banDoi = '/tu-vi/ban-doi';
  static const bloc = '/lich-bloc';

  static Route<dynamic>? onGenerateRoute(RouteSettings s) {
    final Widget? page = switch (s.name) {
      calendar => const CalendarScreen(),
      multiCalendar => const MultiCalendarScreen(),
      familyCalendar => const FamilyScreen(),
      catholicCalendar => const CatholicScreen(),
      buddhistCalendar => const BuddhistScreen(),
      bloc => const BlocScreen(),
      vanNien => VanNienScreen(year: s.arguments as int? ?? 2027),
      tet2027 => const Tet2027Screen(),
      haiLoc => const HaiLocScreen(),
      khaiBut => const KhaiButScreen(),
      tienTao => const TienTaoScreen(),
      tarot => const TarotScreen(),
      tuVi2026 => const TuVi2026Screen(),
      games => const GamesScreen(),
      caro => const CaroScreen(),
      bauCua => const BauCuaScreen(),
      news => const NewsScreen(),
      newsDetail => NewsDetailScreen(slug: s.arguments as String? ?? ''),
      settings => const SettingsScreen(),
      privacy => const PrivacyScreen(),
      tuVi => const TuViHomeScreen(),
      xinXam => const XinXamScreen(),
      ngayTot => const NgayTotScreen(),
      banDoi => const BanDoiScreen(),
      _ => null,
    };
    if (page == null) return null;
    return MaterialPageRoute(builder: (_) => page, settings: s);
  }
}
