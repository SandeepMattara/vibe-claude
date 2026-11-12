import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../logic/calendar_extras.dart';
import '../logic/weather_codes.dart';

/// Dự báo theo giờ của một ngày — mở khi bấm vào dòng thời tiết dưới lịch.
///
/// Open-Meteo chỉ có dự báo cho khoảng 16 ngày tới; ngày ngoài khoảng đó trả
/// mảng rỗng, lúc này hiện câu báo thay vì danh sách trống.
class HourlyForecastScreen extends StatefulWidget {
  const HourlyForecastScreen({super.key, required this.date});

  final DateTime date;

  @override
  State<HourlyForecastScreen> createState() => _HourlyForecastScreenState();
}

class _Hour {
  const _Hour({
    required this.time,
    required this.code,
    required this.temp,
    this.rainChance,
    this.wind,
  });

  final DateTime time;
  final int code;
  final double temp;
  final int? rainChance;
  final double? wind;
}

class _HourlyForecastScreenState extends State<HourlyForecastScreen> {
  List<_Hour>? _hours;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _dateStr =>
      '${widget.date.year}-${widget.date.month.toString().padLeft(2, '0')}-${widget.date.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _hours = null;
      _error = null;
    });
    try {
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$weatherLat&longitude=$weatherLon'
        '&hourly=temperature_2m,weathercode,precipitation_probability,windspeed_10m'
        '&timezone=$weatherTz&start_date=$_dateStr&end_date=$_dateStr',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (res.statusCode != 200) {
        setState(() => _error = 'Máy chủ thời tiết trả lỗi ${res.statusCode}.');
        return;
      }
      final hourly = (jsonDecode(res.body) as Map)['hourly'] as Map<String, dynamic>?;
      final times = (hourly?['time'] as List?)?.cast<String>() ?? const [];
      final codes = (hourly?['weathercode'] as List?) ?? const [];
      final temps = (hourly?['temperature_2m'] as List?) ?? const [];
      final rains = (hourly?['precipitation_probability'] as List?) ?? const [];
      final winds = (hourly?['windspeed_10m'] as List?) ?? const [];

      final out = <_Hour>[];
      for (var i = 0; i < times.length; i++) {
        final t = DateTime.tryParse(times[i]);
        if (t == null) continue;
        out.add(_Hour(
          time: t,
          code: (codes.elementAtOrNull(i) as num?)?.toInt() ?? 0,
          temp: (temps.elementAtOrNull(i) as num?)?.toDouble() ?? 0,
          rainChance: (rains.elementAtOrNull(i) as num?)?.round(),
          wind: (winds.elementAtOrNull(i) as num?)?.toDouble(),
        ));
      }
      setState(() => _hours = out);
    } catch (e) {
      if (mounted) setState(() => _error = 'Không tải được dự báo. Kiểm tra kết nối mạng.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.date;
    return AppPage(
      title: 'Thời tiết theo giờ',
      children: [
        Text(
          '${CalendarExtras.weekdayName(d)}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}',
          style: AppText.h2,
        ),
        const SizedBox(height: 12),
        if (_error != null)
          _Notice(text: _error!, onRetry: _load)
        else if (_hours == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_hours!.isEmpty)
          const _Notice(text: 'Chưa có dự báo cho ngày này — Open-Meteo chỉ dự báo khoảng 16 ngày tới.')
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, h) in _hours!.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.line),
                  _HourRow(hour: h),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({required this.hour});

  final _Hour hour;

  @override
  Widget build(BuildContext context) {
    final extras = [
      if (hour.rainChance != null && hour.rainChance! > 0) '🌧 ${hour.rainChance}%',
      if (hour.wind != null) '💨 ${hour.wind!.round()} km/h',
    ].join('  ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              '${hour.time.hour.toString().padLeft(2, '0')}:00',
              style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.inkSoft),
            ),
          ),
          Text(weatherEmoji(hour.code), style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  weatherLabel(hour.code),
                  style: AppText.sans(size: 14, weight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (extras.isNotEmpty)
                  Text(extras, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('${hour.temp.round()}°', style: AppText.sans(size: 17, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: AppText.body),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Thử lại'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                side: BorderSide(color: AppColors.primaryDark),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 36),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
