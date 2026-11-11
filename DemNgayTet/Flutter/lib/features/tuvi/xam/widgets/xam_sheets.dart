import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text.dart';
import '../data/xam_history.dart';
import '../data/xam_models.dart';
import '../data/xam_repository.dart';

Widget _sheetFrame(BuildContext context, {required String title, required Widget child, Widget? action}) {
  return SafeArea(
    child: Center(
      child: ConstrainedBox(
        // Trên iPad sheet không kéo hết chiều ngang.
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(child: Text(title, style: AppText.h2)),
                  ?action,
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

Future<T?> _show<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.bg,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
      builder: builder,
    );

String _two(int n) => n.toString().padLeft(2, '0');

Widget _numberBadge(int id) => Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.lineStrong),
      ),
      child: Text(_two(id), style: AppText.serif(size: 17, color: AppColors.primaryDark)),
    );

/// Tra cứu toàn bộ 100 quẻ của một bộ (phần thêm của app). Trả về quẻ được chọn.
Future<({XamSystem system, int id})?> showXamBrowser(
  BuildContext context, {
  required XamMeta meta,
  required XamSystem initial,
}) {
  return _show(context, (context) {
    return DefaultTabController(
      length: XamSystem.values.length,
      initialIndex: XamSystem.values.indexOf(initial),
      child: _sheetFrame(
        context,
        title: 'Tra cứu 100 quẻ',
        child: Column(
          children: [
            TabBar(
              labelColor: AppColors.primaryDark,
              unselectedLabelColor: AppColors.inkSoft,
              indicatorColor: AppColors.primaryDeep,
              labelStyle: AppText.sans(size: 14.5, weight: FontWeight.w700),
              tabs: [for (final s in XamSystem.values) Tab(text: s.label)],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final s in XamSystem.values)
                    ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: meta.index[s]!.length,
                      separatorBuilder: (_, _) => Divider(height: 1, color: AppColors.line),
                      itemBuilder: (context, i) {
                        final e = meta.index[s]![i];
                        return ListTile(
                          leading: _numberBadge(e.id),
                          title: Text(
                            [e.title, if (e.titleHan.isNotEmpty) e.titleHan].join(' · '),
                            style: AppText.bodyStrong,
                          ),
                          subtitle: Text(
                            [if (e.grade.isNotEmpty) 'Xăm ${e.grade}', e.summary].join(' — '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: AppColors.inkSoft),
                          ),
                          onTap: () => Navigator.of(context).pop((system: s, id: e.id)),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  });
}

/// Các quẻ đã rút, lưu trên máy. Trả về mục được chọn để mở lại lời giải.
Future<XamHistoryEntry?> showXamHistory(
  BuildContext context, {
  required XamMeta meta,
  required List<XamHistoryEntry> entries,
  required Future<void> Function() onClear,
}) {
  return _show(context, (context) {
    return _sheetFrame(
      context,
      title: 'Quẻ đã rút',
      action: entries.isEmpty
          ? null
          : TextButton(
              onPressed: () async {
                await onClear();
                if (context.mounted) Navigator.of(context).pop();
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.bad, minimumSize: const Size(44, 44)),
              child: const Text('Xoá hết'),
            ),
      child: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Chưa có quẻ nào được rút trên máy này. Lịch sử chỉ lưu số quẻ, bộ xăm và thời điểm — không lưu câu hỏi.',
                  textAlign: TextAlign.center,
                  style: AppText.body,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: entries.length,
              separatorBuilder: (_, _) => Divider(height: 1, color: AppColors.line),
              itemBuilder: (context, i) {
                final e = entries[i];
                final idx = meta.index[e.system]![e.id - 1];
                final d = e.at;
                return ListTile(
                  leading: _numberBadge(e.id),
                  title: Text('${e.system.label} · ${idx.title}', style: AppText.bodyStrong),
                  subtitle: Text(
                    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}'
                    '${idx.grade.isNotEmpty ? ' · Xăm ${idx.grade}' : ''} · ${meta.intent(e.intent).label}',
                    style: AppText.caption.copyWith(color: AppColors.inkSoft),
                  ),
                  onTap: () => Navigator.of(context).pop(e),
                );
              },
            ),
    );
  });
}
