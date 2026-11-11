import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../news/data/news_repository.dart' show ContentBlock;

/// Một trang chữ của web (Giới thiệu / Chính sách) đã chuyển thành block.
class AboutPage {
  const AboutPage({this.eyebrow = '', this.title = '', this.lead = '', this.updated = '', this.blocks = const []});

  final String eyebrow, title, lead;

  /// Dòng "Cập nhật lần cuối: …" (chỉ trang chính sách có).
  final String updated;
  final List<ContentBlock> blocks;

  factory AboutPage.fromJson(Map<String, dynamic> j) => AboutPage(
        eyebrow: j['eyebrow'] as String? ?? '',
        title: j['title'] as String? ?? '',
        lead: j['lead'] as String? ?? '',
        updated: j['updated'] as String? ?? '',
        blocks: [for (final b in j['blocks'] as List? ?? const []) Map<String, dynamic>.from(b as Map)],
      );
}

/// Nội dung `assets/about/about.json` (sinh bởi `crawler/about_crawl.py`).
class AboutData {
  const AboutData({
    this.siteName = 'Lộc Đầu Năm',
    this.siteDescription = '',
    this.tagline = '',
    this.logo,
    this.about = const AboutPage(),
    this.privacy = const AboutPage(),
  });

  final String siteName, siteDescription, tagline;
  final String? logo;
  final AboutPage about, privacy;
}

abstract final class AboutRepository {
  static Future<AboutData>? _cache;

  /// Không ném lỗi: thiếu file thì trả dữ liệu rỗng.
  static Future<AboutData> load() => _cache ??= _load();

  static Future<AboutData> _load() async {
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/about/about.json')) as Map<String, dynamic>;
      final site = (j['site'] as Map?) ?? const {};
      return AboutData(
        siteName: site['name'] as String? ?? 'Lộc Đầu Năm',
        siteDescription: site['description'] as String? ?? '',
        tagline: site['tagline'] as String? ?? '',
        logo: site['logo'] as String?,
        about: AboutPage.fromJson(Map<String, dynamic>.from(j['about'] as Map? ?? const {})),
        privacy: AboutPage.fromJson(Map<String, dynamic>.from(j['privacy'] as Map? ?? const {})),
      );
    } catch (_) {
      return const AboutData();
    }
  }
}
