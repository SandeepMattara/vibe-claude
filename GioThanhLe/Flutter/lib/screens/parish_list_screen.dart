import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../ads.dart';
import '../custom_churches.dart';
import '../models.dart';
import 'map_screen.dart';
import 'app_drawer.dart';
import 'parish_detail_screen.dart';

/// Danh sách giáo xứ.
/// - [diocese] == null: màn chính — tự lấy vị trí, chọn giáo phận gần nhất,
///   sắp giáo xứ theo khoảng cách.
/// - Có [diocese]: mở từ menu "Giờ Lễ Việt Nam".
class ParishListScreen extends StatefulWidget {
  const ParishListScreen({super.key, this.diocese});

  final Diocese? diocese;

  bool get isHome => diocese == null;

  @override
  State<ParishListScreen> createState() => _ParishListScreenState();
}

class _ParishListScreenState extends State<ParishListScreen> {
  late Future<List<Parish>> _future;
  Diocese? _diocese;
  String _query = '';
  bool _nearby = false;
  bool _locating = false;
  Position? _pos;

  @override
  void initState() {
    super.initState();
    _diocese = widget.diocese;
    _future = _load();
  }

  Future<List<Parish>> _load() async {
    if (!widget.isHome) return loadParishes(_diocese!);
    final dioceses = await loadDioceses();
    // Màn chính: thử lấy vị trí, không làm phiền nếu bị từ chối.
    if (mounted) setState(() => _locating = true);
    final error = await _locate();
    if (mounted) setState(() => _locating = false);
    _nearby = error == null;
    if (_pos == null) {
      _diocese = dioceses.first;
      return _withCustom(await loadParishes(_diocese!));
    }
    // Giáo phận gần nhất = giáo phận chứa giáo xứ gần nhất.
    Diocese best = dioceses.first;
    List<Parish>? bestList;
    var bestDist = double.infinity;
    for (final d in dioceses) {
      final list = await loadParishes(d);
      for (final p in list) {
        final m = _distance(p);
        if (m != null && m < bestDist) {
          bestDist = m;
          best = d;
          bestList = list;
        }
      }
    }
    _diocese = best;
    return _withCustom(bestList ?? await loadParishes(best));
  }

  /// Màn chính: gộp nhà thờ người dùng tự thêm vào danh sách gần đây.
  Future<List<Parish>> _withCustom(List<Parish> list) async => [
    ...await CustomChurches.instance.load(),
    ...list,
  ];

  /// Cập nhật lại vị trí rồi sắp giáo xứ theo khoảng cách.
  Future<void> _relocate() async {
    setState(() => _locating = true);
    final error = await _locate();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _nearby = error == null;
    });
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          action: SnackBarAction(
            label: 'Cài đặt',
            onPressed: Geolocator.openAppSettings,
          ),
        ),
      );
    }
  }

  Future<String?> _locate() async {
    if (kScreenshotMode) {
      // Ảnh store: cố định ở Nhà thờ Đức Bà Sài Gòn.
      _pos = Position(
        latitude: 10.7798,
        longitude: 106.6990,
        timestamp: DateTime.now(),
        accuracy: 10,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      return null;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'Vui lòng bật dịch vụ vị trí (GPS)';
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return 'Cần quyền vị trí để tìm giáo xứ gần bạn';
    }
    try {
      _pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      _pos = await Geolocator.getLastKnownPosition();
    }
    return _pos == null ? 'Không lấy được vị trí, thử lại sau' : null;
  }

  /// Khoảng cách đường chim bay (mét), null nếu thiếu toạ độ.
  double? _distance(Parish p) => _pos == null || p.lat == null
      ? null
      : Geolocator.distanceBetween(
          _pos!.latitude,
          _pos!.longitude,
          p.lat!,
          p.lng!,
        );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      drawer: widget.isHome ? const AppDrawer() : null,
      bottomNavigationBar: widget.isHome ? const BannerAdView() : null,
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Bản đồ',
            icon: const Icon(Icons.map_outlined),
            onPressed: () async {
              final list = await _future;
              if (!context.mounted) return;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MapScreen(
                    parishes: list,
                    title: _diocese?.name ?? 'Bản đồ nhà thờ',
                    center: _pos == null
                        ? null
                        : LatLng(_pos!.latitude, _pos!.longitude),
                  ),
                ),
              );
            },
          ),
        ],
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.isHome ? 'Giờ lễ gần bạn' : 'Giờ lễ'),
            if (_diocese != null)
              Text(_diocese!.name, style: theme.textTheme.labelMedium),
          ],
        ),
      ),
      body: FutureBuilder<List<Parish>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Lỗi tải dữ liệu: ${snap.error}'));
          }
          if (!snap.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  if (_locating) ...[
                    const SizedBox(height: 12),
                    const Text('Đang xác định vị trí của bạn…'),
                  ],
                ],
              ),
            );
          }
          final all = snap.data!;
          final q = normalize(_query.trim());
          final list = all
              .where((p) => q.isEmpty || p.searchKey.contains(q))
              .toList();
          final dist = {
            if (_nearby)
              for (final p in list) p: _distance(p),
          };
          if (_nearby) {
            list.sort(
              (a, b) => (dist[a] ?? double.infinity).compareTo(
                dist[b] ?? double.infinity,
              ),
            );
          }
          final now = DateTime.now();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: SearchBar(
                  hintText: 'Tìm trong ${_diocese?.name ?? 'giáo phận'}…',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    onPressed: _locating ? null : _relocate,
                    icon: _locating
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location, size: 18),
                    label: const Text('Giáo xứ gần đây'),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${list.length} giáo xứ · Hôm nay ${dayLabels[dayIndexOf(now)]}'
                    '${_nearby ? ' · Gần bạn nhất' : ''}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(child: Text('Không tìm thấy giáo xứ'))
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: list.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, indent: 88),
                        itemBuilder: (_, i) => _ParishTile(
                          parish: list[i],
                          all: all,
                          now: now,
                          distance: dist[list[i]],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ParishTile extends StatelessWidget {
  const _ParishTile({
    required this.parish,
    required this.all,
    required this.now,
    this.distance,
  });

  final Parish parish;
  final List<Parish> all;
  final DateTime now;
  final double? distance;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final next = parish.nextMassToday(now);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: ParishThumb(url: parish.image, size: 56),
      title: Text(
        parish.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(parish.address, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            !parish.hasSchedule
                ? 'Chưa có lịch lễ'
                : next == null
                ? 'Hôm nay đã hết lễ'
                : 'Lễ kế tiếp: $next',
            style: TextStyle(
              color: next == null ? scheme.outline : scheme.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      trailing: distance == null
          ? const Icon(Icons.chevron_right)
          : Text(
              formatDistance(distance!),
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ParishDetailScreen(parish: parish, all: all),
        ),
      ),
    );
  }
}

class ParishThumb extends StatelessWidget {
  const ParishThumb({super.key, required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.church_outlined),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: url == null
          ? placeholder
          : ParishImage(
              url: url!,
              width: size,
              height: size,
              fallback: placeholder,
            ),
    );
  }
}

/// Ảnh nhà thờ: ảnh web (có cache) hoặc ảnh người dùng chụp lưu trong máy.
class ParishImage extends StatelessWidget {
  const ParishImage({
    super.key,
    required this.url,
    required this.fallback,
    this.width,
    this.height,
  });

  final String url;
  final Widget fallback;
  final double? width, height;

  @override
  Widget build(BuildContext context) => url.startsWith('http')
      ? CachedNetworkImage(
          imageUrl: url,
          width: width,
          height: height,
          fit: BoxFit.cover,
          placeholder: (_, _) => fallback,
          errorWidget: (_, _, _) => fallback,
        )
      : Image.file(
          File(url),
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
}

String formatDistance(double m) => m < 1000
    ? '${(m / 10).round() * 10} m'
    : '${(m / 1000).toStringAsFixed(m < 10000 ? 1 : 0).replaceAll('.', ',')} km';
