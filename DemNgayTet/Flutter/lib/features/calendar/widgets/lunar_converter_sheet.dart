import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../logic/calendar_extras.dart';
import '../logic/viet_calendar.dart';

/// Bảng đổi ngày âm → ngày dương (phần mở rộng của app; web chỉ có dương → âm).
/// Trả về ngày dương người dùng muốn xem, hoặc `null` nếu đóng bảng.
Future<DateTime?> showLunarConverter(BuildContext context, {required VietLunar initial}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.bg,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _ConverterSheet(initial: initial),
  );
}

class _ConverterSheet extends StatefulWidget {
  const _ConverterSheet({required this.initial});

  final VietLunar initial;

  @override
  State<_ConverterSheet> createState() => _ConverterSheetState();
}

class _ConverterSheetState extends State<_ConverterSheet> {
  late int _day = widget.initial.day;
  late int _month = widget.initial.month;
  late bool _leap = widget.initial.leap;
  late final _year = TextEditingController(text: '${widget.initial.year}');

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  DateTime? get _result {
    final y = int.tryParse(_year.text);
    if (y == null) return null;
    return VietCalendar.toSolar(_day, _month, y, leap: _leap);
  }

  Widget _dropdown(String label, int value, int max, ValueChanged<int> onChanged) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value,
          isDense: true,
          isExpanded: true,
          menuMaxHeight: 320,
          items: [for (var i = 1; i <= max; i++) DropdownMenuItem(value: i, child: Text('$i'))],
          onChanged: (v) => v == null ? null : onChanged(v),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final y = int.tryParse(_year.text);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Đổi ngày âm sang ngày dương', style: AppText.h2),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _dropdown('Ngày âm', _day, 30, (v) => setState(() => _day = v))),
                const SizedBox(width: 10),
                Expanded(child: _dropdown('Tháng âm', _month, 12, (v) => setState(() => _month = v))),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _year,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                    decoration: const InputDecoration(labelText: 'Năm âm', border: OutlineInputBorder(), isDense: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            CheckboxListTile(
              value: _leap,
              onChanged: (v) => setState(() => _leap = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primaryDeep,
              title: Text('Tháng nhuận', style: AppText.bodyStrong),
            ),
            const SizedBox(height: 4),
            AppCard(
              color: AppColors.surfaceWarm,
              child: r == null
                  ? Text(
                      'Ngày âm này không tồn tại trong khoảng tra cứu 1900–2100.',
                      style: AppText.body,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Dương lịch', style: AppText.caption),
                        const SizedBox(height: 2),
                        Text(
                          '${CalendarExtras.weekdayName(r)}, ${r.day.toString().padLeft(2, '0')}/${r.month.toString().padLeft(2, '0')}/${r.year}',
                          style: AppText.h2,
                        ),
                        if (y != null) ...[
                          const SizedBox(height: 4),
                          Text('Năm ${VietCalendar.yearCanChi(y)}', style: AppText.body),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Xem ngày này',
              icon: Icons.event_available,
              expand: true,
              onPressed: r == null ? null : () => Navigator.of(context).pop(r),
            ),
          ],
        ),
      ),
    );
  }
}
