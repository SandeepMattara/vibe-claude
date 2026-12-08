import 'package:flutter/material.dart';

import 'models.dart';
import 'sync.dart';

enum SyncMode { push, pull }

/// Liệt kê khác biệt giữa app và sheet, hỏi xác nhận trước khi ghi.
/// Trả về true nếu người dùng đồng ý.
Future<bool> confirmSync(BuildContext context, SyncDiff d, SyncMode mode) async {
  final cs = Theme.of(context).colorScheme;
  final push = mode == SyncMode.push;
  final items = <Widget>[];
  var willWrite = 0;
  var lost = 0;
  var sheetOnly = 0;

  Widget line(IconData icon, Color color, String date, String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(
                    text: '$date  ',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: text),
              ]), style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
      );

  for (final r in rooms) {
    final rd = d.rooms[r.id]!;
    if (rd.isSame) continue;
    items.add(Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text('${r.name} · ${r.floor}',
          style: const TextStyle(fontWeight: FontWeight.bold)),
    ));
    for (final a in rd.onlyApp) {
      if (push) {
        willWrite++;
        items.add(line(Icons.add_circle_outline, cs.primary, dmy(a.date),
            'chưa có trên sheet → thêm (${money(a.total)})'));
      } else {
        lost++;
        items.add(line(Icons.warning_amber, cs.error, dmy(a.date),
            'chỉ có trên app → sẽ MẤT (${money(a.total)})'));
      }
    }
    for (final (a, s) in rd.changed) {
      willWrite++;
      String st(BillRow x) => x.paid ? 'Đã nhận' : 'Chưa nhận';
      final parts = <String>[
        if (a.total != s.total || !RoomDiff.same(a, s, paid: false))
          push
              ? '${money(s.total)} → ${money(a.total)}'
              : '${money(a.total)} → ${money(s.total)}',
        if (a.paid != s.paid)
          push ? '${st(s)} → ${st(a)}' : '${st(a)} → ${st(s)}',
      ];
      items.add(line(Icons.sync_alt, cs.tertiary, dmy(a.date),
          '${push ? 'ghi đè sheet' : 'cập nhật app'}: ${parts.join(' · ')}'));
    }
    if (rd.paidOnSheet.isNotEmpty) {
      final n = rd.paidOnSheet.length;
      final range = n == 1
          ? dmy(rd.paidOnSheet.first.$1.date)
          : '${dmy(rd.paidOnSheet.first.$1.date)} – ${dmy(rd.paidOnSheet.last.$1.date)}';
      if (push) {
        sheetOnly += n;
        items.add(line(Icons.info_outline, cs.onSurfaceVariant, '$n tháng',
            '"Đã nhận" trên sheet khác app → giữ nguyên sheet ($range)'));
      } else {
        willWrite += n;
        items.add(line(Icons.download, cs.primary, '$n tháng',
            'cập nhật "Đã nhận" theo sheet ($range)'));
      }
    }
    for (final s in rd.onlySheet) {
      if (push) {
        sheetOnly++;
        items.add(line(Icons.info_outline, cs.onSurfaceVariant, dmy(s.date),
            'chỉ có trên sheet → giữ nguyên (${money(s.total)})'));
      } else {
        willWrite++;
        items.add(line(Icons.download, cs.primary, dmy(s.date),
            'chưa có trên app → thêm (${money(s.total)})'));
      }
    }
  }

  final note = push
      ? (sheetOnly > 0
          ? 'Sheet có $sheetOnly tháng mới hơn app (giữ nguyên trên sheet). Nên "Tải từ sheet về" để app cập nhật.'
          : null)
      : (lost > 0
          ? '$lost tháng chỉ có trên app (chưa lên sheet được) sẽ bị xoá.'
          : null);

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(push ? 'Sync lên sheet' : 'Sheet có thay đổi'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(push ? 'App và sheet đang khác nhau:' : 'Cập nhật app theo sheet:',
                  style: TextStyle(color: cs.onSurfaceVariant)),
              ...items,
              if (note != null) ...[
                const SizedBox(height: 10),
                Text(note,
                    style: TextStyle(
                        color: push ? cs.onSurfaceVariant : cs.error,
                        fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(willWrite == 0 && lost == 0 ? 'Đóng' : 'Huỷ')),
        if (willWrite > 0 || lost > 0)
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(push ? 'Ghi $willWrite tháng lên sheet' : 'OK, cập nhật'),
          ),
      ],
    ),
  );
  return ok == true;
}
