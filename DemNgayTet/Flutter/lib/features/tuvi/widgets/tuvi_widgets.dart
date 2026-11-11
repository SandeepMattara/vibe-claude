import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';

/// Khối nội dung có tiêu đề (tương ứng `.panel` của web).
class TuViPanel extends StatelessWidget {
  const TuViPanel({super.key, this.title, this.icon, required this.children, this.color});

  final String? title;
  final String? icon;
  final List<Widget> children;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(children: [
              if (icon != null) ...[
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.bgAlt, borderRadius: BorderRadius.circular(10)),
                  child: Text(icon!, style: AppText.sans(size: 17, color: AppColors.primaryDark, height: 1)),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(title!, style: AppText.h3)),
            ]),
            const SizedBox(height: 12),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// Dòng chú thích nguồn nhỏ (`.source-line`).
class SourceLine extends StatelessWidget {
  const SourceLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 8), child: Text(text, style: AppText.caption));
}

/// Đoạn văn thân bài luận: cỡ chữ đọc lâu, chọn/sao chép được.
class ReadingParagraph extends StatelessWidget {
  const ReadingParagraph(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SelectableText(text, style: AppText.sans(size: 15.5, height: 1.62, color: AppColors.ink)),
      );
}

/// Khối gập/mở (`<details>` của web).
class TuViDetails extends StatelessWidget {
  const TuViDetails({super.key, required this.summary, required this.children, this.initiallyExpanded = false});

  final String summary;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        expandedAlignment: Alignment.topLeft,
        collapsedBackgroundColor: AppColors.surfaceWarm,
        backgroundColor: AppColors.surfaceWarm,
        iconColor: AppColors.primaryDark,
        collapsedIconColor: AppColors.primaryDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.line),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.line),
        ),
        title: Text(summary, style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.inkSoft)),
        children: children,
      ),
    );
  }
}

/// Một lựa chọn của [PickField].
class PickOption<T> {
  const PickOption(this.value, this.label, {this.enabled = true});

  final T value;
  final String label;
  final bool enabled;
}

/// Ô chọn thay cho `<select>`: chạm để mở danh sách dạng bảng kéo lên — dễ bấm trên
/// điện thoại và cuộn được danh sách dài (năm 1900–2100).
class PickField<T> extends StatelessWidget {
  const PickField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder = 'Chọn',
    this.required = false,
    this.enabled = true,
    this.allowClear = false,
  });

  final String label;
  final T? value;
  final List<PickOption<T>> options;
  final ValueChanged<T?> onChanged;
  final String placeholder;
  final bool required;
  final bool enabled;

  /// Cho phép chọn lại dòng trống "Chọn" như `<option value="">` của web.
  final bool allowClear;

  Future<void> _open(BuildContext context) async {
    final index = options.indexWhere((o) => o.value == value);
    final picked = await showModalBottomSheet<(bool, T?)>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (context) {
        final controller = ScrollController(initialScrollOffset: index > 3 ? (index - 3) * 48.0 : 0);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(alignment: Alignment.centerLeft, child: Text(label, style: AppText.h3)),
              ),
              Flexible(
                child: ListView.builder(
                  controller: controller,
                  shrinkWrap: true,
                  itemExtent: 48,
                  itemCount: options.length + (allowClear ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (allowClear && i == 0) {
                      return ListTile(
                        dense: true,
                        title: Text(placeholder, style: AppText.sans(color: AppColors.inkMuted)),
                        onTap: () => Navigator.pop(context, (true, null)),
                      );
                    }
                    final o = options[i - (allowClear ? 1 : 0)];
                    final on = o.value == value;
                    return ListTile(
                      dense: true,
                      enabled: o.enabled,
                      selected: on,
                      selectedTileColor: AppColors.bgAlt,
                      title: Text(
                        o.label,
                        style: AppText.sans(
                          weight: on ? FontWeight.w700 : FontWeight.w500,
                          color: o.enabled ? AppColors.ink : AppColors.inkMuted,
                        ),
                      ),
                      trailing: on ? Icon(Icons.check, color: AppColors.primaryDark, size: 20) : null,
                      onTap: () => Navigator.pop(context, (true, o.value)),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null) onChanged(picked.$2);
  }

  @override
  Widget build(BuildContext context) {
    final current = options.where((o) => o.value == value).firstOrNull;
    return Semantics(
      button: true,
      label: '$label: ${current?.label ?? placeholder}',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? () => _open(context) : null,
        child: InputDecorator(
          decoration: tuviInputDecoration('$label${required ? ' *' : ''}'),
          child: Row(children: [
            Expanded(
              child: Text(
                current?.label ?? placeholder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.sans(
                  size: 15.5,
                  weight: FontWeight.w600,
                  color: current == null || !enabled ? AppColors.inkMuted : AppColors.ink,
                ),
              ),
            ),
            Icon(Icons.expand_more, size: 20, color: AppColors.inkSoft),
          ]),
        ),
      ),
    );
  }
}

InputDecoration tuviInputDecoration(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.inkSoft),
      hintStyle: AppText.sans(size: 14.5, color: AppColors.inkMuted),
      isDense: true,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.primaryDeep, width: 1.6),
      ),
    );

/// Dãy nút chọn một (thay cho radio / nhóm nút chế độ xem).
class ChoiceBar<T> extends StatelessWidget {
  const ChoiceBar({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: v == value,
            onSelected: (_) => onChanged(v),
            showCheckmark: false,
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: v == value ? AppColors.primaryDeep : AppColors.lineStrong),
            labelStyle: AppText.sans(
              size: 13.5,
              weight: FontWeight.w700,
              color: v == value ? AppColors.onPrimary : AppColors.inkSoft,
            ),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          ),
      ],
    );
  }
}

/// Trạng thái "chưa có lá số" dùng chung cho các trang cần lá số.
class TuViEmptyState extends StatelessWidget {
  const TuViEmptyState({super.key, required this.title, this.message, required this.buttonLabel, required this.onPressed});

  final String title;
  final String? message;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 34),
      child: Column(
        children: [
          Text('☯', style: AppText.serif(size: 46, color: AppColors.primaryDeep, height: 1)),
          const SizedBox(height: 12),
          Text(title, style: AppText.h2, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(message!, style: AppText.body, textAlign: TextAlign.center),
          ],
          const SizedBox(height: 18),
          PrimaryButton(label: buttonLabel, icon: Icons.edit_calendar_outlined, onPressed: onPressed),
        ],
      ),
    );
  }
}

/// Vòng xoay kèm lời nhắn khi bộ luận đang chạy.
class TuViBusy extends StatelessWidget {
  const TuViBusy(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Column(children: [
          SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.primaryDeep)),
          const SizedBox(height: 12),
          Text(text, style: AppText.caption, textAlign: TextAlign.center),
        ]),
      );
}

void tuviToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}
