import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../data/db/database.dart';
import '../../data/repositories/task_repository.dart';
import '../providers.dart';

/// Sheet nhập số tiền (và ảnh ở giai đoạn 2). Trả về Entry đã ghi hoặc null nếu hủy.
Future<EntryItem?> showAddEntrySheet(BuildContext context, TaskItem task) {
  return showModalBottomSheet<EntryItem>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddEntrySheet(task: task),
  );
}

class _AddEntrySheet extends ConsumerStatefulWidget {
  const _AddEntrySheet({required this.task});
  final TaskItem task;

  @override
  ConsumerState<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<_AddEntrySheet> {
  final _price = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final task = widget.task;
    final price = parseMoney(_price.text);
    if (task.hasPrice && (price == null || price <= 0)) {
      setState(() => _error = 'Nhập số tiền lớn hơn 0');
      return;
    }
    setState(() => _saving = true);
    try {
      final entry =
          await ref.read(taskRepositoryProvider).addEntry(task, price: price);
      if (mounted) Navigator.of(context).pop(entry);
    } on TaskException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(task.name, style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          if (task.hasPrice)
            TextField(
              controller: _price,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsInputFormatter()],
              style: theme.textTheme.headlineSmall,
              decoration: InputDecoration(
                labelText: 'Số tiền',
                suffixText: '₫',
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _confirm(),
            )
          else if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          if (task.hasPhoto) ...[
            const SizedBox(height: 16),
            Text('Đính kèm ảnh sẽ có ở giai đoạn 2',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _saving ? null : _confirm,
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }
}

