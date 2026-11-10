import 'package:flutter/material.dart';

import '../models.dart';
import 'add_church_screen.dart';
import 'kinh_screen.dart';
import 'kinh_thanh_screen.dart';
import 'phan_biet_screen.dart';
import 'lich_screen.dart';
import 'my_churches_screen.dart';
import 'notification_settings_screen.dart';
import 'loi_chua_screen.dart';
import 'parish_detail_screen.dart';
import 'parish_list_screen.dart';
import 'voice_settings_screen.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  void _go(BuildContext context, Widget page) {
    Navigator.of(context)
      ..pop()
      ..push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return NavigationDrawer(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/icon/icon.png', width: 48),
              ),
              const SizedBox(width: 14),
              Text(
                'Giờ Thánh Lễ',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const Divider(indent: 24, endIndent: 24),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.church_outlined),
          title: const Text('Giờ Lễ Việt Nam'),
          subtitle: const Text('Chọn giáo phận, tìm nhà thờ toàn quốc'),
          onTap: () => _go(context, const DioceseListScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.favorite_border),
          title: const Text('Nhà thờ của tôi'),
          subtitle: const Text('Yêu thích, nhắc giờ lễ'),
          onTap: () => _go(context, const MyChurchesScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.add_location_alt_outlined),
          title: const Text('Thêm nhà thờ'),
          subtitle: const Text('Nhà thờ chưa có trong danh sách'),
          onTap: () => _go(context, const AddChurchScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.auto_stories_outlined),
          title: const Text('Phụng Vụ'),
          subtitle: const Text('Lời Chúa mỗi ngày'),
          onTap: () => _go(context, const PhungVuScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.calendar_month_outlined),
          title: const Text('Lịch Công Giáo'),
          subtitle: const Text('Lễ trọng, lễ kính, lễ nhớ cả năm'),
          onTap: () => _go(context, const LichScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.menu_book_outlined),
          title: const Text('Tất cả Kinh'),
          subtitle: const Text('Hơn 200 kinh nguyện'),
          onTap: () => _go(context, const KinhScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.volunteer_activism_outlined),
          title: const Text('Kinh yêu thích'),
          subtitle: const Text('Các kinh bạn đã thả tim'),
          onTap: () => _go(context, const KinhScreen(initialTab: 1)),
        ),
        const Divider(indent: 24, endIndent: 24),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.auto_stories),
          title: const Text('Câu chuyện Kinh Thánh'),
          subtitle: const Text('Tóm tắt các câu chuyện Cựu Ước, Tân Ước'),
          onTap: () => _go(context, const TruyenKinhThanhScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.history_edu),
          title: const Text('Lịch sử Cựu Ước'),
          subtitle: const Text('Các thời kỳ từ Tổ phụ đến Macabê'),
          onTap: () => _go(context, const CuuUocScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.account_tree_outlined),
          title: const Text('Phân biệt các Giáo hội'),
          subtitle: const Text('Công giáo, Chính Thống, Tin Lành, Anh giáo'),
          onTap: () => _go(context, const PhanBietScreen()),
        ),
        const Divider(indent: 24, endIndent: 24),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.record_voice_over_outlined),
          title: const Text('Giọng đọc'),
          subtitle: const Text('Chọn giọng, tốc độ đọc Lời Chúa'),
          onTap: () => _go(context, const VoiceSettingsScreen()),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.notifications_outlined),
          title: const Text('Thông báo'),
          subtitle: const Text('Lời Chúa mỗi sáng, nhắc giờ lễ'),
          onTap: () => _go(context, const NotificationSettingsScreen()),
        ),
      ],
    );
  }
}

/// Chọn giáo phận + ô tìm kiếm trên toàn bộ dữ liệu cả nước.
class DioceseListScreen extends StatefulWidget {
  const DioceseListScreen({super.key});

  @override
  State<DioceseListScreen> createState() => _DioceseListScreenState();
}

class _DioceseListScreenState extends State<DioceseListScreen> {
  late final Future<List<(Diocese, List<Parish>)>> _future = _loadAll();
  String _query = '';

  static Future<List<(Diocese, List<Parish>)>> _loadAll() async {
    final ds = await loadDioceses();
    return [for (final d in ds) (d, await loadParishes(d))];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Giờ Lễ Việt Nam')),
      body: FutureBuilder<List<(Diocese, List<Parish>)>>(
        future: _future,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!;
          final q = normalize(_query.trim());
          final total = data.fold<int>(0, (n, e) => n + e.$2.length);
          Widget list;
          if (q.isEmpty) {
            list = ListView.separated(
              itemCount: data.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final (d, parishes) = data[i];
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.church)),
                  title: Text(
                    d.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${parishes.length} nhà thờ'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ParishListScreen(diocese: d),
                    ),
                  ),
                );
              },
            );
          } else {
            final hits = [
              for (final (d, parishes) in data)
                for (final p in parishes)
                  if (p.searchKey.contains(q)) (d, p, parishes),
            ];
            list = hits.isEmpty
                ? const Center(child: Text('Không tìm thấy nhà thờ'))
                : ListView.separated(
                    itemCount: hits.length.clamp(0, 300),
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final (d, p, all) = hits[i];
                      return ListTile(
                        title: Text(
                          p.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${d.name}\n${p.address}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        isThreeLine: true,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ParishDetailScreen(parish: p, all: all),
                          ),
                        ),
                      );
                    },
                  );
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SearchBar(
                  hintText: 'Tìm trong $total nhà thờ cả nước…',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              if (q.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Kết quả trên toàn quốc',
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                ),
              Expanded(child: list),
            ],
          );
        },
      ),
    );
  }
}

class PhungVuScreen extends StatelessWidget {
  const PhungVuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phụng Vụ')),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.menu_book)),
            title: const Text(
              'Lời Chúa mỗi ngày',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text('Bài đọc, Tin Mừng và suy niệm hằng ngày'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const LoiChuaScreen())),
          ),
        ],
      ),
    );
  }
}
