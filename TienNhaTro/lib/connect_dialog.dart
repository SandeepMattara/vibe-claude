import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

import 'store.dart';

const kSheetUrl =
    'https://docs.google.com/spreadsheets/d/1npP5I_5RbxOYZpIg16bu76areKHP6YAhLqQmDZBkcmc/edit';

/// Kết nối sheet theo 2 bước, không cần gõ gì:
/// ① copy code Apps Script + mở sheet  ② dán URL web app từ clipboard.
Future<void> showConnectDialog(BuildContext context, Store store) =>
    showDialog(context: context, builder: (_) => _ConnectDialog(store: store));

class _ConnectDialog extends StatefulWidget {
  final Store store;
  const _ConnectDialog({required this.store});

  @override
  State<_ConnectDialog> createState() => _ConnectDialogState();
}

class _ConnectDialogState extends State<_ConnectDialog> {
  bool _copied = false;
  bool _checking = false;
  String? _msg;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    if (widget.store.scriptUrl.isNotEmpty) _check(widget.store.scriptUrl, save: false);
  }

  Future<void> _step1() async {
    final code = await rootBundle.loadString('assets/Code.gs');
    await Clipboard.setData(ClipboardData(text: code));
    setState(() => _copied = true);
    await launchUrl(Uri.parse(kSheetUrl), mode: LaunchMode.externalApplication);
  }

  Future<void> _step2() async {
    final clip = (await Clipboard.getData('text/plain'))?.text?.trim() ?? '';
    final m = RegExp(r'https://script\.google\.com/[^\s]+/exec').firstMatch(clip);
    if (m == null) {
      setState(() {
        _ok = false;
        _msg = 'Clipboard chưa có URL dạng https://script.google.com/…/exec';
      });
      return;
    }
    await _check(m.group(0)!, save: true);
  }

  Future<void> _check(String url, {required bool save}) async {
    setState(() {
      _checking = true;
      _msg = null;
    });
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (j['ok'] != true) throw Exception();
      if (save) await widget.store.setScriptUrl(url);
      setState(() {
        _ok = true;
        _msg = 'Đã kết nối: ${j['name']} ✓';
      });
    } catch (_) {
      setState(() {
        _ok = false;
        _msg = 'URL không phản hồi. Kiểm tra lại "Ai có quyền truy cập: Bất kỳ ai".';
      });
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const steps = TextStyle(fontSize: 13, height: 1.5);
    return AlertDialog(
      title: const Text('Kết nối Google Sheet'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.tonalIcon(
                onPressed: _step1,
                icon: Icon(_copied ? Icons.check : Icons.copy),
                label: const Text('① Copy code & mở sheet'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Trong sheet vừa mở:\n'
                '• Tiện ích mở rộng (Extensions) → Apps Script\n'
                '• Xoá code có sẵn → Dán (⌘V / Ctrl+V) → Lưu 💾\n'
                '• Triển khai (Deploy) → Tuỳ chọn triển khai mới → ⚙ Ứng dụng web\n'
                '• Ai có quyền truy cập: Bất kỳ ai (Anyone) → Triển khai\n'
                '• Cho phép quyền truy cập (Advanced → Go to … → Allow)\n'
                '• Bấm Sao chép URL ứng dụng web',
                style: steps,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _checking ? null : _step2,
                icon: _checking
                    ? const SizedBox(
                        width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.content_paste),
                label: const Text('② Dán URL đã copy'),
              ),
              if (_msg != null) ...[
                const SizedBox(height: 10),
                Text(_msg!, style: TextStyle(color: _ok ? cs.primary : cs.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Đóng')),
      ],
    );
  }
}
