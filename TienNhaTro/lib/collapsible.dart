import 'package:flutter/material.dart';

/// Hiện [recent] luôn; [older] ẩn sau nút mở/thu gọn (mặc định thu gọn).
class OlderSection extends StatefulWidget {
  final List<Widget> recent;
  final List<Widget> older;
  const OlderSection({super.key, required this.recent, required this.older});

  @override
  State<OlderSection> createState() => _OlderSectionState();
}

class _OlderSectionState extends State<OlderSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.older.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...widget.recent,
        if (n > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _open = !_open),
                icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
                label: Text(_open ? 'Thu gọn' : 'Xem $n tháng cũ'),
              ),
            ),
          ),
        if (_open) ...widget.older,
      ],
    );
  }
}
