import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../custom_churches.dart';
import '../models.dart';
import '../my_churches.dart';
import 'parish_detail_screen.dart';
import 'parish_list_screen.dart' show ParishThumb;

/// Bản đồ nhà thờ (OpenStreetMap). Bấm ghim để xem tóm tắt + mở chi tiết.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.parishes,
    this.center,
    this.title = 'Bản đồ nhà thờ',
  });

  final List<Parish> parishes;
  final LatLng? center; // vị trí người dùng nếu có
  final String title;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  Parish? _selected;
  late final List<Parish> _all = [
    ...widget.parishes.where((p) => p.lat != null),
  ];

  @override
  void initState() {
    super.initState();
    // Thêm nhà thờ người dùng tự thêm (nếu chưa có trong danh sách).
    CustomChurches.instance.load().then((custom) {
      if (!mounted) return;
      setState(() {
        for (final p in custom) {
          if (p.lat != null && !_all.contains(p)) _all.add(p);
        }
      });
    });
  }

  LatLng get _start {
    if (widget.center != null) return widget.center!;
    if (_all.isEmpty) return const LatLng(10.7798, 106.699);
    final lat = _all.map((p) => p.lat!).reduce((a, b) => a + b) / _all.length;
    final lng = _all.map((p) => p.lng!).reduce((a, b) => a + b) / _all.length;
    return LatLng(lat, lng);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: _start,
              initialZoom: widget.center != null ? 14 : 11,
              onTap: (_, _) => setState(() => _selected = null),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.hdc.thanhle',
              ),
              MarkerLayer(
                markers: [
                  for (final p in _all)
                    Marker(
                      point: LatLng(p.lat!, p.lng!),
                      width: 40,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () => setState(() => _selected = p),
                        child: Icon(
                          Icons.location_on,
                          size: 40,
                          color: p == _selected
                              ? scheme.tertiary
                              : MyChurches.instance.isFavorite(p) ||
                                    CustomChurches.isCustom(p)
                              ? Colors.orange.shade700
                              : scheme.primary,
                        ),
                      ),
                    ),
                  if (widget.center != null)
                    Marker(
                      point: widget.center!,
                      width: 22,
                      height: 22,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
              const RichAttributionWidget(
                attributions: [TextSourceAttribution('© OpenStreetMap')],
              ),
            ],
          ),
          if (_selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 24,
              child: Card(
                elevation: 6,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ParishThumb(url: _selected!.image, size: 56),
                  title: Text(
                    _selected!.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    !_selected!.hasSchedule
                        ? 'Chưa có lịch lễ'
                        : _selected!.nextMassToday(now) == null
                        ? 'Hôm nay đã hết lễ'
                        : 'Lễ kế tiếp: ${_selected!.nextMassToday(now)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ParishDetailScreen(parish: _selected!, all: _all),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
