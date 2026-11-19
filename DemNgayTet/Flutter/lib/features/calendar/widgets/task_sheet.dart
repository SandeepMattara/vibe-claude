import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/task_store.dart';

/// Mở form tạo việc; trả về việc mới (chưa lưu) thuộc lịch [calendar].
Future<CalendarTask?> showTaskSheet(BuildContext context, {required DateTime initialDate, String calendar = 'work'}) {
  return showModalBottomSheet<CalendarTask>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TaskSheet(initialDate: initialDate, calendar: calendar),
  );
}

class _TaskSheet extends StatefulWidget {
  const _TaskSheet({required this.initialDate, required this.calendar});
  final DateTime initialDate;
  final String calendar;
  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  final _titleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  late DateTime _date;
  TaskType _type = TaskType.todo;
  TaskPriority _priority = TaskPriority.none;
  int _color = 0xFFFFC107;

  static const _colors = [0xFFFFC107, 0xFF2196F3, 0xFF4CAF50, 0xFFF44336, 0xFF9C27B0];
  static const _priorityLabels = ['Không có', 'Thấp', 'Trung bình', 'Cao'];

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final task = CalendarTask(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      date: _date,
      title: title,
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      location: _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
      type: _type,
      priority: _priority,
      color: _color,
      createdAt: DateTime.now(),
      calendar: widget.calendar,
    );
    Navigator.pop(context, task);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E1E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Icon(Icons.close, color: Colors.white70),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Việc cần làm',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _confirm,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                child: Icon(Icons.check, color: AppColors.onPrimary, size: 20),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(color: const Color(0xFF2C2C2E), borderRadius: BorderRadius.circular(12)),
            child: TextField(
              controller: _titleCtrl,
              style: TextStyle(color: AppColors.ink, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Tiêu đề',
                hintStyle: TextStyle(color: AppColors.inkMuted),
                border: _fieldBorder,
                enabledBorder: _fieldBorder,
                focusedBorder: _fieldBorder,
                contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              ),
              autofocus: true,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: const Color(0xFF2C2C2E), borderRadius: BorderRadius.circular(12)),
            child: TextField(
              controller: _noteCtrl,
              style: TextStyle(color: AppColors.ink, fontSize: 14),
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Ghi chú',
                hintStyle: TextStyle(color: AppColors.inkMuted),
                border: _fieldBorder,
                enabledBorder: _fieldBorder,
                focusedBorder: _fieldBorder,
                contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _RowItem(
            label: 'Ngày',
            trailing: GestureDetector(
              onTap: _pickDate,
              child: Text(
                _fmtDate(_date),
                style: const TextStyle(color: Color(0xFFFFD60A), fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _RowItem(
            label: 'Mức độ ưu tiên',
            trailing: DropdownButton<TaskPriority>(
              value: _priority,
              dropdownColor: const Color(0xFF2C2C2E),
              underline: const SizedBox(),
              style: const TextStyle(color: Colors.white70, fontSize: 14),
              icon: const Icon(Icons.unfold_more, color: Colors.white38, size: 18),
              items: TaskPriority.values
                  .map((p) => DropdownMenuItem(value: p, child: Text(_priorityLabels[p.index])))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _priority = v);
              },
            ),
          ),
          const SizedBox(height: 8),
          _RowItem(
            label: 'Màu',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: _colors
                  .map((c) => GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(left: 6),
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: _color == c ? Border.all(color: Colors.white, width: 2) : null,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: _locationCtrl,
              style: TextStyle(color: AppColors.ink, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Nhập vị trí',
                hintStyle: TextStyle(color: AppColors.inkMuted),
                border: _fieldBorder,
                enabledBorder: _fieldBorder,
                focusedBorder: _fieldBorder,
                contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem({required this.label, required this.trailing});
  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
        decoration: BoxDecoration(
          color: const Color(0xFF2C2C2E),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
          const Spacer(),
          trailing,
        ]),
      );
}

/// Ô nhập trong sheet: bo góc như khung, không viền (nền lấy theo theme).
final _fieldBorder = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none);
