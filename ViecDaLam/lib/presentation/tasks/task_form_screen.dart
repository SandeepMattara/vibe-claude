import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/database.dart';
import '../../data/repositories/task_repository.dart';
import '../../domain/task_type.dart';
import '../providers.dart';

/// Tạo mới (task == null) hoặc sửa một việc.
class TaskFormScreen extends ConsumerStatefulWidget {
  const TaskFormScreen({super.key, this.task});
  final TaskItem? task;

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

enum _DeleteChoice { archive, delete }

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  late final TextEditingController _name;
  late TaskType _type;
  late bool _hasPrice;
  late bool _hasPhoto;
  late bool _isFavorite;
  String? _nameError;
  bool _saving = false;

  bool get _isEdit => widget.task != null;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _name = TextEditingController(text: t?.name ?? '');
    _type = t?.type ?? TaskType.repeating;
    _hasPrice = t?.hasPrice ?? false;
    _hasPhoto = t?.hasPhoto ?? false;
    _isFavorite = t?.isFavorite ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'Hãy nhập tên công việc');
      return;
    }
    setState(() => _saving = true);
    final repo = ref.read(taskRepositoryProvider);
    try {
      final t = widget.task;
      if (t == null) {
        await repo.createTask(
          name: _name.text,
          type: _type,
          hasPrice: _hasPrice,
          hasPhoto: _hasPhoto,
          isFavorite: _isFavorite,
        );
      } else {
        await repo.updateTask(
          t.copyWith(
            name: _name.text,
            type: _type,
            hasPrice: _hasPrice,
            hasPhoto: _hasPhoto,
            isFavorite: _isFavorite,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on TaskException catch (e) {
      setState(() {
        _nameError = e.message;
        _saving = false;
      });
    }
  }

  Future<void> _delete() async {
    final task = widget.task!;
    final choice = await showDialog<_DeleteChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa "${task.name}"?'),
        content: const Text(
          'Lưu trữ: ẩn việc khỏi danh sách nhưng vẫn giữ lịch sử cho thống kê.\n\n'
          'Xóa hẳn: xóa việc cùng toàn bộ lịch sử và ảnh, không khôi phục được.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DeleteChoice.delete),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Xóa hẳn'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _DeleteChoice.archive),
            child: const Text('Lưu trữ'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final repo = ref.read(taskRepositoryProvider);
    if (choice == _DeleteChoice.archive) {
      await repo.archiveTask(task.id);
    } else {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xóa hẳn?'),
          content: const Text('Toàn bộ lịch sử và ảnh của việc này sẽ mất.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Xóa hẳn'),
            ),
          ],
        ),
      );
      if (sure != true) return;
      await repo.deleteTaskPermanently(task.id);
    }
    // true = việc đã bị gỡ khỏi danh sách, màn Chi tiết cũng đóng theo.
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Sửa công việc' : 'Công việc mới'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Lưu trữ / Xóa',
              icon: const Icon(Icons.delete_outline),
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _name,
              autofocus: !_isEdit,
              textCapitalization: TextCapitalization.sentences,
              style: Theme.of(context).textTheme.titleLarge,
              decoration: InputDecoration(
                labelText: 'Tên công việc',
                border: const OutlineInputBorder(),
                errorText: _nameError,
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 20),
            SegmentedButton<TaskType>(
              segments: [
                for (final t in TaskType.values)
                  ButtonSegment(value: t, label: Text(t.label)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('Có giá tiền'),
              value: _hasPrice,
              onChanged: (v) => setState(() => _hasPrice = v),
            ),
            SwitchListTile(
              title: const Text('Cho phép đính kèm ảnh'),
              value: _hasPhoto,
              onChanged: (v) => setState(() => _hasPhoto = v),
            ),
            SwitchListTile(
              title: const Text('Yêu thích (hiện ở widget)'),
              value: _isFavorite,
              onChanged: (v) => setState(() => _isFavorite = v),
            ),
            if (_isEdit)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  'Đổi cấu hình không ảnh hưởng tới dữ liệu đã ghi.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _saving ? null : _save,
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }
}
