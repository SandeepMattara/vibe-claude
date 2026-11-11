// Hai "trang" của cuốn lịch — dựng theo renderCalendar/renderMonth/renderPersonal trong
// utilities-ui.js và khung #calendar của home.html.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../logic/calendar_book.dart';
import '../logic/calendar_personal.dart';

Color verdictColor(String status) => switch (status) {
      'favorable' => AppColors.good,
      'caution' => AppColors.bad,
      'mixed' => AppColors.primaryDeep,
      _ => AppColors.inkMuted,
    };

/// Mặt ngày lớn: dải tháng, thứ, số ngày, ngày đầy đủ, ô âm lịch.
class AlmanacDateFace extends StatelessWidget {
  const AlmanacDateFace({super.key, required this.day});
  final Map<String, dynamic> day;

  @override
  Widget build(BuildContext context) {
    final p = calendarDateParts(day['date'] as String);
    final lunar = day['lunar'] as Map;
    final sunday = p.weekday == 'Chủ nhật';
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lineStrong),
        boxShadow: [BoxShadow(color: AppColors.primaryDeep.withValues(alpha: .15), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(gradient: AppColors.heroGradient),
            child: Text('Tháng ${p.month} · ${p.year}',
                textAlign: TextAlign.center, style: AppText.sans(size: 15, weight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
          const SizedBox(height: 10),
          Text(p.weekday, style: AppText.sans(size: 16, weight: FontWeight.w700, color: sunday ? AppColors.tetRed : AppColors.inkSoft)),
          Text('${p.day}',
              style: AppText.serif(size: 96, height: 1.05, color: sunday ? AppColors.tetRed : AppColors.primaryDark)),
          Text(displayDate(day['date'] as String), style: AppText.h3),
          const SizedBox(height: 12),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceWarm,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Column(children: [
                  Text('ÂM LỊCH', style: AppText.eyebrow),
                  Text('${lunar['day']}', style: AppText.serif(size: 34, color: AppColors.primaryDark)),
                ]),
                const SizedBox(width: 14),
                Expanded(
                  child: Text('Tháng ${lunar['month']}${lunar['leap'] == true ? ' nhuận' : ''} · năm ${day['yearName']}',
                      style: AppText.sans(size: 15, weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lưới tháng + chú giải + danh sách ngày có ghi nghi.
class AlmanacMonth extends StatelessWidget {
  const AlmanacMonth({
    super.key,
    required this.selected,
    required this.days,
    required this.purpose,
    required this.natal,
    required this.onPick,
    required this.onMonth,
  });

  final String selected;
  final List<Map<String, dynamic>> days;
  final String purpose;
  final NatalPillars? natal;
  final ValueChanged<String> onPick;
  final ValueChanged<int> onMonth;

  @override
  Widget build(BuildContext context) {
    final parts = selected.split('-');
    final year = parts[0], month = parts[1];
    final offset = (DateTime.utc(int.parse(year), int.parse(month), 1).weekday + 6) % 7;
    final verdicts = [for (final d in days) purposeVerdict(d, purpose, natal)];
    final cells = <Widget>[
      for (var i = 0; i < offset; i++) const SizedBox.shrink(),
      for (var i = 0; i < days.length; i++) _cell(days[i], verdicts[i]),
    ];
    final ranked = [for (var i = 0; i < days.length; i++) if (verdicts[i].status == 'favorable') days[i]];
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Tháng trước',
                onPressed: year == '1900' && month == '01' ? null : () => onMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(child: Text('Tháng ${int.parse(month)} / $year', textAlign: TextAlign.center, style: AppText.h3)),
              IconButton(
                tooltip: 'Tháng sau',
                onPressed: year == '2100' && month == '12' ? null : () => onMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(children: [
            for (final w in const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'])
              Expanded(
                child: Text(w,
                    textAlign: TextAlign.center,
                    style: AppText.sans(size: 12, weight: FontWeight.w700, color: w == 'CN' ? AppColors.tetRed : AppColors.inkMuted)),
              ),
          ]),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: .82,
            children: cells,
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 6, children: [
            _legend('favorable', 'Có ghi nghi'),
            _legend('caution', 'Có ghi kỵ'),
            _legend('mixed', 'Có xung trụ sinh'),
          ]),
          const SizedBox(height: 8),
          Text('Số lớn: ngày dương · Số nhỏ: ngày âm. Chọn một ngày để lật lịch.', style: AppText.caption),
          const SizedBox(height: 12),
          if (purpose == 'general')
            Text(
                'Chọn một việc cụ thể để xem các ngày được bảng nghi kỵ ghi là phù hợp. Màu trong lịch phản ánh việc đã chọn và đối chiếu lá số nếu có.',
                style: AppText.body)
          else if (ranked.isNotEmpty) ...[
            Text('Ngày có ghi nghi: ${purposeOf(purpose).label}', style: AppText.h3),
            const SizedBox(height: 4),
            Text(
                '${natal != null ? 'Đã loại các ngày có lục xung với một trong bốn trụ sinh theo lớp đối chiếu đang dùng.' : 'Đang lọc theo bảng lịch chung.'} Đây là danh sách để cân nhắc thêm điều kiện thực tế.',
                style: AppText.caption),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final d in ranked)
                OutlinedButton(
                  onPressed: () => onPick(d['date'] as String),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ink,
                    side: BorderSide(color: AppColors.lineStrong),
                    minimumSize: const Size(44, 44),
                    shape: const StadiumBorder(),
                  ),
                  child: Text('${displayDate(d['date'] as String)} · ${d['dayName']}', style: AppText.sans(size: 13.5, weight: FontWeight.w700)),
                ),
            ]),
          ] else
            Text(
                'Không có ngày nào trong tháng thỏa điều kiện lọc hiện tại. Có thể xem từng ngày hoặc chuyển tháng; không tự gán một ngày khác thành ngày tốt.',
                style: AppText.body),
        ],
      ),
    );
  }

  Widget _legend(String status, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: verdictColor(status), shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
      ]);

  Widget _cell(Map<String, dynamic> d, Verdict v) {
    final date = d['date'] as String;
    final isSel = date == selected;
    final lunar = d['lunar'] as Map;
    final sunday = calendarDateParts(date).weekday == 'Chủ nhật';
    final ld = lunar['day'] as int;
    final dot = v.status == 'neutral' ? null : verdictColor(v.status);
    return Semantics(
      button: true,
      selected: isSel,
      label: '${displayDate(date)} · âm ${lunar['day']}/${lunar['month']}${lunar['leap'] == true ? ' nhuận' : ''} · ${v.label}',
      child: Material(
        color: isSel ? AppColors.primary : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onPick(date),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isSel ? AppColors.primaryDeep : AppColors.line),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${int.parse(date.substring(8))}',
                    style: AppText.sans(size: 16, weight: FontWeight.w800, color: sunday && !isSel ? AppColors.tetRed : AppColors.ink, height: 1.1)),
                Text(ld == 1 ? '$ld/${lunar['month']}${lunar['leap'] == true ? 'n' : ''}' : '$ld',
                    style: AppText.sans(size: 10.5, color: ld == 1 ? AppColors.tetRed : AppColors.inkMuted, height: 1.1)),
                const SizedBox(height: 3),
                Container(width: 6, height: 6, decoration: BoxDecoration(color: dot ?? Colors.transparent, shape: BoxShape.circle)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Trang phải: "Việc nên làm trong ngày" + chi tiết (renderCalendar).
class AlmanacDayDetails extends StatelessWidget {
  const AlmanacDayDetails({super.key, required this.day, required this.verdict});
  final Map<String, dynamic> day;
  final Verdict verdict;

  @override
  Widget build(BuildContext context) {
    final d = day;
    final cel = d['celestial'] as Map;
    final transitions = (d['transitions'] as List).cast<Map>();
    final hours = (d['hours'] as List).cast<Map>().where((h) => h['auspicious'] == true).toList();
    final term = d['term'] as Map, dir = d['directions'] as Map;
    List<String> labels(String key) {
      final l = [for (final x in (d[key] as List).cast<Map>()) if (x['medical'] != true) '${x['label']}'];
      return l.isEmpty ? const ['Không có mục sinh hoạt được ghi.'] : l;
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Text('CẨM NANG TRONG NGÀY', style: AppText.eyebrow)),
            Text('✦', style: AppText.sans(color: AppColors.primaryDark)),
          ]),
          const SizedBox(height: 6),
          Text('Việc nên làm trong ngày', style: AppText.h2),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: verdictColor(verdict.status).withValues(alpha: .1),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: verdictColor(verdict.status).withValues(alpha: .6)),
              ),
              child: Text(verdict.label, style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: verdictColor(verdict.status))),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _pill('Ngày ', '${d['dayName']}'),
            _pill('Tháng tiết khí ', '${d['monthName']}'),
            _pill('Thần ngày ', cel['auspicious'] == true ? 'Hoàng đạo' : 'Hắc đạo', tail: ' · ${cel['name']}'),
          ]),
          if (transitions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.primaryDeep.withValues(alpha: .5)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Ngày chuyển tiết khí', style: AppText.bodyStrong),
                for (final t in transitions)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${t['name']} bắt đầu lúc ${(t['at'] as String).substring(11)} UTC+7. Bảng chính tính tại 12:00. '
                      'Trước mốc: ${(t['before'] as Map)['monthName']}, Trực ${(t['before'] as Map)['officer']}, ${((t['before'] as Map)['celestial'] as Map)['name']}. '
                      'Từ mốc: ${(t['after'] as Map)['monthName']}, Trực ${(t['after'] as Map)['officer']}, ${((t['after'] as Map)['celestial'] as Map)['name']}. '
                      'Bảng nghi kỵ có thể đổi theo tháng tiết khí.',
                      style: AppText.sans(size: 14, color: AppColors.inkSoft),
                    ),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, c) {
            final yi = _list('Nên làm theo lịch chung', labels('yiItems'), AppColors.good);
            final ji = _list('Cần tránh theo lịch chung', labels('jiItems'), AppColors.bad);
            return c.maxWidth >= 440
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: yi),
                    const SizedBox(width: 12),
                    Expanded(child: ji),
                  ])
                : Column(children: [yi, const SizedBox(height: 12), ji]);
          }),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.3,
            children: [
              _fact('Kiến trừ thập nhị trực', 'Trực ${d['officer']}'),
              _fact('Nhị thập bát tú', 'Sao ${d['mansion']}'),
              _fact('Tiết khí tại mốc tra', '${term['name']}'),
              _fact('Hỷ thần / Tài thần', '${dir['joy']} / ${dir['wealth']}'),
            ],
          ),
          const SizedBox(height: 14),
          Text('Giờ hoàng đạo theo chi ngày', style: AppText.h3),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final h in hours)
              Container(
                width: 104,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceWarm,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(children: [
                  Text('${h['branch']}', style: AppText.sans(size: 15, weight: FontWeight.w800, color: AppColors.primaryDark)),
                  Text('${h['range']}', style: AppText.sans(size: 12.5)),
                  Text('${h['name']}', style: AppText.caption),
                ]),
              ),
          ]),
          const SizedBox(height: 10),
          Text(
              'Giờ tính theo UTC+7. Phần giờ Tý ở đây là 00:00–00:59; chưa áp dụng đoạn 23:00 vì khác quy ước đổi ngày. Các mục y tế và sinh sản không được dùng để chọn thời điểm chăm sóc sức khỏe.',
              style: AppText.caption),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Quy tắc và nguồn lịch', style: AppText.bodyStrong),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${d['convention']}', style: AppText.sans(size: 13.5, color: AppColors.inkSoft)),
                const SizedBox(height: 8),
                Text(
                    'Ghi nghi là điều bảng ghi nên làm; ghi kỵ là điều bảng ghi nên tránh. Hoàng đạo là tên phân loại thần ngày, không tự quyết mọi việc đều thuận. Các lớp có thể cho chỉ dẫn khác nhau.',
                    style: AppText.sans(size: 13.5, color: AppColors.inkSoft)),
                TextButton(
                  onPressed: () => launchUrl(Uri.parse('https://6tail.cn/calendar/api.html'), mode: LaunchMode.externalApplication),
                  style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark, padding: EdgeInsets.zero, minimumSize: const Size(44, 44)),
                  child: const Text('lunar-javascript 1.7.7 · tài liệu tác giả (MIT)'),
                ),
                Text(
                    'Lịch âm dân sự được tính riêng theo UTC+7 như lá số. Phiên bản ${d['ruleset']}. Trong app, bảng được tính ngay trên máy, không cần mạng.',
                    style: AppText.sans(size: 13.5, color: AppColors.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String k, String v, {String tail = ''}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppColors.bgAlt, borderRadius: BorderRadius.circular(10)),
        child: Text.rich(TextSpan(style: AppText.sans(size: 13.5, color: AppColors.inkSoft), children: [
          TextSpan(text: k),
          TextSpan(text: v, style: AppText.sans(size: 13.5, weight: FontWeight.w800)),
          TextSpan(text: tail),
        ])),
      );

  Widget _list(String title, List<String> items, Color accent) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 3, width: 32, color: accent),
          const SizedBox(height: 6),
          Text(title, style: AppText.sans(size: 15, weight: FontWeight.w800, color: accent)),
          const SizedBox(height: 6),
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('• $s', style: AppText.sans(size: 14.5)),
            ),
        ]),
      );

  Widget _fact(String k, String v) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surfaceWarm,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
          Text(v, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.sans(size: 14.5, weight: FontWeight.w800)),
        ]),
      );
}

/// Khối "đối chiếu riêng" (renderPersonal).
class AlmanacPersonal extends StatelessWidget {
  const AlmanacPersonal({super.key, required this.day, required this.personal, required this.onSetup, this.onClear});
  final Map<String, dynamic> day;
  final PersonalDay? personal;
  final VoidCallback onSetup;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final p = personal;
    if (p == null) {
      return AppCard(
        color: AppColors.surfaceWarm,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Xem thêm ngày ứng với lá số của bạn', style: AppText.h3),
          const SizedBox(height: 6),
          Text(
              'Hiện bạn đang xem lịch chung. Lập lá số để đối chiếu thiên can ngày với Nhật Chủ và địa chi ngày với bốn trụ sinh.',
              style: AppText.body),
          const SizedBox(height: 10),
          GhostButton(label: 'Lập lá số để đối chiếu →', onPressed: onSetup),
          const SizedBox(height: 8),
          Text('Chỉ dùng ngày giờ sinh trên máy này, không cần đăng nhập và không gửi đi đâu.', style: AppText.caption),
        ]),
      );
    }
    final dayStem = '${day['dayName']}'.split(' ').first;
    return AppCard(
      color: AppColors.surfaceWarm,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('ĐỐI CHIẾU RIÊNG · ${p.checksum}', style: AppText.eyebrow),
        const SizedBox(height: 6),
        Text(p.summary, style: AppText.h3),
        const SizedBox(height: 6),
        Text.rich(TextSpan(style: AppText.body, children: [
          TextSpan(text: 'Can ngày $dayStem là '),
          TextSpan(text: p.god?.vi ?? 'chưa xác định', style: AppText.bodyStrong),
          const TextSpan(text: ' so với Nhật Chủ trong lá số.'),
        ])),
        const SizedBox(height: 6),
        Text(p.advice, style: AppText.body),
        const SizedBox(height: 6),
        if (p.relations.isNotEmpty)
          for (final r in p.relations) Text('• ${r.text}', style: AppText.body)
        else
          Text(
              'Không thấy các cặp hợp, xung, hại, phá hoặc tự hình được bảng quy tắc ghi nhận giữa chi ngày và từng trụ sinh. Điều này không tự xác nhận ngày hợp mọi việc.',
              style: AppText.body),
        const SizedBox(height: 8),
        Text(p.notice, style: AppText.caption),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          TextButton(onPressed: onSetup, child: const Text('Đổi ngày giờ sinh')),
          if (onClear != null)
            TextButton(onPressed: onClear, style: TextButton.styleFrom(foregroundColor: AppColors.bad), child: const Text('Xoá đối chiếu')),
        ]),
      ]),
    );
  }
}
