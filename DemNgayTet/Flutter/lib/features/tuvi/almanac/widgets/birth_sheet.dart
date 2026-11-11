import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../data/birth_store.dart';

/// Nhập ngày giờ sinh (dương lịch) cho lớp đối chiếu riêng. Giờ 23 chưa hỗ trợ như web.
Future<AlmanacBirth?> showBirthSheet(BuildContext context, AlmanacBirth? initial) {
  return showModalBottomSheet<AlmanacBirth>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.bg,
    builder: (_) => _BirthSheet(initial: initial),
  );
}

class _BirthSheet extends StatefulWidget {
  const _BirthSheet({this.initial});
  final AlmanacBirth? initial;
  @override
  State<_BirthSheet> createState() => _BirthSheetState();
}

class _BirthSheetState extends State<_BirthSheet> {
  late DateTime _date = widget.initial == null
      ? DateTime(1990, 1, 1)
      : DateTime(widget.initial!.year, widget.initial!.month, widget.initial!.day);
  late int _hour = widget.initial?.hour ?? 12;
  late int _minute = widget.initial?.minute ?? 0;

  @override
  Widget build(BuildContext context) {
    final d = _date;
    return SafeArea(
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Nhập thông tin sinh', style: AppText.h2),
                const SizedBox(height: 6),
                Text('Dương lịch, giờ Việt Nam (UTC+7). Dùng để tính bốn trụ ngay trên máy.', style: AppText.caption),
                const SizedBox(height: 16),
                GhostButton(
                  icon: Icons.cake_outlined,
                  label: 'Ngày sinh: ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}',
                  expand: true,
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(1900),
                      lastDate: DateTime(2100, 12, 31),
                      locale: const Locale('vi'),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _hour,
                      decoration: const InputDecoration(labelText: 'Giờ sinh'),
                      items: [for (var h = 0; h < 23; h++) DropdownMenuItem(value: h, child: Text(h.toString().padLeft(2, '0')))],
                      onChanged: (v) => setState(() => _hour = v ?? _hour),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _minute,
                      decoration: const InputDecoration(labelText: 'Phút sinh'),
                      items: [for (var m = 0; m < 60; m++) DropdownMenuItem(value: m, child: Text(m.toString().padLeft(2, '0')))],
                      onChanged: (v) => setState(() => _minute = v ?? _minute),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Text('23 — chưa hỗ trợ quy tắc đổi ngày', style: AppText.caption),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Đối chiếu với lịch',
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(AlmanacBirth(_date.year, _date.month, _date.day, _hour, _minute)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
