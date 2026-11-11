import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/tuvi_models.dart';

/// Bảng Tứ Trụ — `baziLayout` (app.js): cùng tên hàng, cùng thứ tự cột.
class BaziTable extends StatelessWidget {
  const BaziTable({super.key, required this.result});

  final Json result;

  static const _cols = ['year', 'month', 'day', 'hour'];
  static const _head = ['Năm', 'Tháng', 'Ngày', 'Giờ'];
  static const _rows = [
    ('Thiên Can', 'stem'), ('Địa Chi', 'branch'), ('Can Chi', 'ganZhi'), ('Ngũ Hành', 'element'),
    ('Thập Thần', 'tenGod'), ('Tàng Can', 'hiddenStems'), ('Thập Thần (Chi)', 'hiddenGods'), ('Nạp Âm', 'naYin'),
  ];

  @override
  Widget build(BuildContext context) {
    final pillars = ((result['bazi'] as Map?)?['pillars'] as Map?) ?? const {};
    String cell(String col, String key) {
      final v = (pillars[col] as Map?)?[key];
      // Web hiện mảng bằng String(): các phần tử nối bằng dấu phẩy.
      return v is List ? v.join(',') : '${v ?? ''}';
    }

    TextStyle st({bool head = false}) => AppText.sans(size: 13.5, weight: head ? FontWeight.w700 : FontWeight.w600, color: head ? AppColors.onPrimary : AppColors.ink, height: 1.35);
    return LayoutBuilder(builder: (context, box) {
      final table = Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: AppColors.line, borderRadius: BorderRadius.circular(10)),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: BoxDecoration(color: AppColors.primary),
            children: [
              for (final h in ['Trụ', ..._head]) Padding(padding: const EdgeInsets.all(8), child: Text(h, style: st(head: true), textAlign: TextAlign.center)),
            ],
          ),
          for (final (label, key) in _rows)
            TableRow(children: [
              Padding(padding: const EdgeInsets.all(8), child: Text(label, style: st().copyWith(color: AppColors.inkSoft, fontSize: 12.5))),
              for (final c in _cols) Padding(padding: const EdgeInsets.all(8), child: Text(cell(c, key), style: st(), textAlign: TextAlign.center)),
            ]),
        ],
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(constraints: BoxConstraints(minWidth: box.maxWidth), child: table),
      );
    });
  }
}

/// Đại vận Bát Tự hai cách khởi vận — `renderBaziLuck` (fortune-ui.js), dựng bằng widget.
class BaziLuck extends StatelessWidget {
  const BaziLuck({super.key, required this.result});

  final Json result;

  @override
  Widget build(BuildContext context) {
    final luck = (result['bazi'] as Map?)?['luck'] as Map?;
    if (luck == null) return Text('Chưa tính được Đại vận Bát Tự.', style: AppText.body);
    final s = AppText.sans(size: 13, height: 1.35);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Đại vận Bát Tự phụ thuộc cách tính thời điểm khởi vận. Chỉ đối chiếu hai pháp do lunar-javascript cung cấp.', style: AppText.caption),
      for (final m in maps(luck['startMethods'])) ...[
        const SizedBox(height: 12),
        if (m['error'] != null)
          Text('${m['error']}', style: AppText.body)
        else ...[
          Text('Pháp ${m['sect']} · ${m['direction']}', style: AppText.h3.copyWith(fontSize: 16)),
          const SizedBox(height: 4),
          Text(
            'Khởi vận sau sinh ${(m['startAfter'] as Map?)?['years'] ?? 0} năm ${(m['startAfter'] as Map?)?['months'] ?? 0} tháng ${(m['startAfter'] as Map?)?['days'] ?? 0} ngày. Ngày bắt đầu: ${m['startDate'] ?? 'Không có dữ liệu'}.',
            style: AppText.body.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 32,
              dataRowMaxHeight: 36,
              columnSpacing: 18,
              horizontalMargin: 8,
              headingTextStyle: s.copyWith(fontWeight: FontWeight.w700, color: AppColors.inkSoft),
              dataTextStyle: s,
              columns: const [
                DataColumn(label: Text('Thứ tự')), DataColumn(label: Text('Từ năm')), DataColumn(label: Text('Đến năm')),
                DataColumn(label: Text('Tuổi theo thư viện')), DataColumn(label: Text('Can Chi')),
              ],
              rows: [
                for (final p in maps(m['periods']).where((p) => '${p['ganZhi'] ?? ''}'.isNotEmpty && (p['index'] as num? ?? 0) > 0))
                  DataRow(cells: [
                    DataCell(Text('${p['index']}')), DataCell(Text('${p['startYear']}')), DataCell(Text('${p['endYear']}')),
                    DataCell(Text('${p['startAge']}–${p['endAge']}')),
                    DataCell(Text('${p['ganZhi']}', style: s.copyWith(fontWeight: FontWeight.w700))),
                  ]),
              ],
            ),
          ),
        ],
      ],
      const SizedBox(height: 8),
      Text('Tài liệu 6tail về cách tính khởi vận: Bát Tự – Đại vận. Đại vận là một lịch chu kỳ truyền thống, không dự đoán ngày mất hay tuổi thọ.', style: AppText.caption),
    ]);
  }
}

/// Đối chiếu Thông dụng – Trung Châu — `renderSchools` (fortune-ui.js).
class SchoolCompare extends StatelessWidget {
  const SchoolCompare({super.key, required this.result});

  final Json result;

  @override
  Widget build(BuildContext context) {
    final c = result['schoolComparison'] as Map?;
    if (c == null) return Text('Chưa có dữ liệu đối chiếu trường phái.', style: AppText.body);
    final diff = c['comparison'] as Map?;
    final error = diff?['error'] ?? c['error'];
    String names(Object? v) => (v as List?)?.join(' · ') ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Lá số gốc giữ nguyên theo bộ quy tắc ${result['ruleset']}. Phần này chỉ dùng để tham khảo cách an sao, không thay lá số chính.', style: AppText.caption),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _MethodBox(title: 'Thông dụng', text: 'Lá số chính đang dùng để luận giải.')),
        const SizedBox(width: 8),
        Expanded(child: _MethodBox(title: 'Trung Châu', text: 'Bản đối chiếu để tham khảo khác biệt.')),
      ]),
      const SizedBox(height: 10),
      if (error != null)
        Text('$error', style: AppText.body)
      else ...[
        Text('${diff?['matchingPalaces'] ?? 0}/12 cung giống nhau; ${diff?['differentPalaces'] ?? 0}/12 cung có khác biệt về an sao.',
            style: AppText.sans(size: 14, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (maps(diff?['differences']).isEmpty) Text('Không phát hiện khác biệt nổi bật ở các cung được đối chiếu.', style: AppText.body),
        for (final d in maps(diff?['differences']))
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Text('${d['defaultPalace']} · ${d['branch']} — có khác biệt', style: AppText.sans(size: 14, weight: FontWeight.w600)),
              children: [
                Text('Thông dụng: ${names((d['default'] as Map?)?['main']).isEmpty ? 'vô chính diệu' : names((d['default'] as Map?)?['main'])}', style: AppText.body),
                Text('Trung Châu: ${names((d['zhongzhou'] as Map?)?['main']).isEmpty ? 'vô chính diệu' : names((d['zhongzhou'] as Map?)?['main'])}', style: AppText.body),
              ],
            ),
          ),
      ],
    ]);
  }
}

class _MethodBox extends StatelessWidget {
  const _MethodBox({required this.title, required this.text});

  final String title, text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.surfaceWarm, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.sans(size: 14, weight: FontWeight.w700)),
          Text(text, style: AppText.caption),
        ]),
      );
}
