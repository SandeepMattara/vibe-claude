import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day_calendar.dart';
import '../../core/formatters.dart';
import '../../data/db/database.dart';
import '../../data/repositories/task_repository.dart';
import '../photos/photo_picker_section.dart';
import '../providers.dart';

/// Bảng ghi/sửa một lần làm.
/// - [existing] != null: sửa giờ, số tiền, ảnh.
/// - [chooseTime]: bổ sung lần quên ghi, cho chọn ngày giờ.
/// Trả về Entry đã ghi (thêm mới) hoặc null.
Future<EntryItem?> showEntrySheet(
  BuildContext context,
  TaskItem task, {
  EntryItem? existing,
  bool chooseTime = false,
}) {
  return showModalBottomSheet<EntryItem>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _EntrySheet(
      task: task,
      existing: existing,
      chooseTime: chooseTime || existing != null,
    ),
  );
}

class _EntrySheet extends ConsumerStatefulWidget {
  const _EntrySheet({
    required this.task,
    required this.existing,
    required this.chooseTime,
  });
  final TaskItem task;
  final EntryItem? existing;
  final bool chooseTime;

  @override
  ConsumerState<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends ConsumerState<_EntrySheet> {
  late final TextEditingController _price;
  late DateTime _time;
  late PhotoSelection _photo;
  String? _error;
  bool _saving = false;

  EntryItem? get _existing => widget.existing;

  /// Hiện ô tiền nếu việc có giá tiền, hoặc lần ghi cũ đã có tiền (cấu hình đổi sau).
  bool get _showPrice => widget.task.hasPrice || _existing?.price != null;
  bool get _showPhoto => widget.task.hasPhoto || _existing?.photoPath != null;

  @override
  void initState() {
    super.initState();
    final e = _existing;
    _price = TextEditingController(
      text: e?.price != null ? formatThousands(e!.price!) : '',
    );
    _time = e?.timestamp ?? DateTime.now();
    _photo = e?.photoPath != null
        ? PhotoSelection.stored(e!.photoPath!)
        : const PhotoSelection.none();
  }

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  // Ngày giờ chọn trong picker là giờ treo tường GMT+7.
  Future<void> _pickDate() async {
    final w = vnWallClock(_time);
    final today = vnWallClock(DateTime.now());
    final lastDate = DateTime(today.year, today.month, today.day);
    var initial = DateTime(w.year, w.month, w.day);
    if (initial.isAfter(lastDate)) initial = lastDate;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: lastDate,
    );
    if (d == null) return;
    setState(
      () => _time = fromVnWallClock(
        d.year,
        d.month,
        d.day,
        w.hour,
        w.minute,
        w.second,
      ),
    );
  }

  Future<void> _pickTime() async {
    final w = vnWallClock(_time);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: w.hour, minute: w.minute),
    );
    if (t == null) return;
    setState(
      () => _time = fromVnWallClock(w.year, w.month, w.day, t.hour, t.minute),
    );
  }

  Future<void> _confirm({bool skipPhoto = false}) async {
    final price = parseMoney(_price.text);
    if (_showPrice && widget.task.hasPrice && (price == null || price <= 0)) {
      setState(() => _error = 'Nhập số tiền lớn hơn 0');
      return;
    }
    if (_showPrice && price != null && price <= 0) {
      setState(() => _error = 'Số tiền phải lớn hơn 0');
      return;
    }
    setState(() => _saving = true);

    final repo = ref.read(taskRepositoryProvider);
    final store = ref.read(photoStoreProvider);
    final photo = skipPhoto ? const PhotoSelection.none() : _photo;
    String? newPhoto; // ảnh mới copy vào kho, xóa lại nếu ghi DB lỗi
    try {
      if (photo.pickedPath != null) {
        newPhoto = await store.importFile(photo.pickedPath!);
      }
      final photoPath = newPhoto ?? photo.stored;
      final e = _existing;
      EntryItem? result;
      if (e == null) {
        result = await repo.addEntry(
          widget.task,
          price: price,
          photoPath: photoPath,
          at: widget.chooseTime ? _time : null,
        );
      } else {
        await repo.updateEntry(
          EntryItem(
            id: e.id,
            taskId: e.taskId,
            timestamp: _time,
            price: _showPrice ? price : null,
            photoPath: photoPath,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(result);
    } catch (err) {
      if (newPhoto != null) await store.delete(newPhoto);
      setState(() {
        _error = err is TaskException ? err.message : 'Không ghi được: $err';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final theme = Theme.of(context);
    final dateText = formatDate(vnWallClock(_time));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _existing == null ? task.name : 'Sửa lần ghi · ${task.name}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            if (widget.chooseTime) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(dateText),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule),
                    label: Text(formatTime(_time)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (_showPrice) ...[
              TextField(
                controller: _price,
                autofocus: _existing == null,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsInputFormatter()],
                style: theme.textTheme.headlineSmall,
                decoration: const InputDecoration(
                  labelText: 'Số tiền',
                  suffixText: '₫',
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 16),
            ],
            if (_showPhoto) ...[
              Text('Ảnh', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              PhotoPickerSection(
                value: _photo,
                onChanged: (p) => setState(() => _photo = p),
                onSkip: _existing == null && !_saving
                    ? () => _confirm(skipPhoto: true)
                    : null,
              ),
              const SizedBox(height: 8),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _saving ? null : _confirm,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Xác nhận'),
            ),
          ],
        ),
      ),
    );
  }
}
