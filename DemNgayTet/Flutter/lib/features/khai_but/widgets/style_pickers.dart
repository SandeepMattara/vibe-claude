import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/khai_but_data.dart';
import '../data/khai_but_styles.dart';

/// Nhãn nhóm điều khiển.
class PickerLabel extends StatelessWidget {
  const PickerLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text.toUpperCase(),
            style: AppText.sans(size: 12, weight: FontWeight.w700, color: AppColors.inkSoft, spacing: 1.2)),
      );
}

/// Viền chọn dùng chung cho các ô.
BoxDecoration _tile(bool selected) => BoxDecoration(
      color: selected ? AppColors.surfaceWarm : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: selected ? AppColors.primaryDeep : AppColors.line, width: selected ? 2 : 1),
    );

/// Chọn kiểu giấy: ô xem thu nhỏ + tên.
class PaperPicker extends StatelessWidget {
  const PaperPicker({super.key, required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<PaperStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final p in PaperStyle.all)
          Semantics(
            button: true,
            selected: p.id == selected,
            label: p.name,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onChanged(p),
              child: Container(
                width: 92,
                padding: const EdgeInsets.all(8),
                decoration: _tile(p.id == selected),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        width: 44,
                        height: 66,
                        child: p.image != null
                            ? Image.asset(p.image!, fit: BoxFit.fill)
                            : DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: p.gradient!,
                                  ),
                                  border: Border.all(color: p.frame!, width: 2),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(p.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: AppText.sans(size: 12, weight: FontWeight.w600, height: 1.25)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Chọn kiểu chữ: mỗi ô viết mẫu bằng chính phông đó.
class FontPicker extends StatelessWidget {
  const FontPicker({super.key, required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<FontChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final f in FontChoice.all)
          Semantics(
            button: true,
            selected: f.id == selected,
            label: f.name,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onChanged(f),
              child: Container(
                constraints: const BoxConstraints(minWidth: 120, minHeight: 64),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: _tile(f.id == selected),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Xuân an khang',
                        style: f.style(size: 17, color: AppColors.ink, height: 1.3).copyWith(shadows: const [])),
                    const SizedBox(height: 2),
                    Text(f.name, style: AppText.caption),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Chọn màu mực.
class InkPicker extends StatelessWidget {
  const InkPicker({super.key, required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<InkStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final i in InkStyle.all)
          Tooltip(
            message: i.name,
            child: Semantics(
              button: true,
              selected: i.id == selected,
              label: i.name,
              child: InkResponse(
                radius: 26,
                onTap: () => onChanged(i),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i.id == selected ? AppColors.primaryDeep : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: i.color,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.lineStrong),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Câu gợi ý của web, chia nhóm; chạm một câu để đưa vào thiệp.
class WishSuggestions extends StatefulWidget {
  const WishSuggestions({super.key, required this.groups, required this.onPick});

  final List<WishGroup> groups;
  final ValueChanged<String> onPick;

  @override
  State<WishSuggestions> createState() => _WishSuggestionsState();
}

class _WishSuggestionsState extends State<WishSuggestions> {
  int _group = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.groups.isEmpty) return const SizedBox.shrink();
    final group = widget.groups[_group.clamp(0, widget.groups.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < widget.groups.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(widget.groups[i].title),
                    selected: i == _group,
                    onSelected: (_) => setState(() => _group = i),
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    side: BorderSide(color: i == _group ? AppColors.primaryDeep : AppColors.line),
                    labelStyle: AppText.sans(
                      size: 13,
                      weight: FontWeight.w700,
                      color: i == _group ? AppColors.onPrimary : AppColors.inkSoft,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final wish in group.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => widget.onPick(wish),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(child: Text(wish, style: AppText.sans(size: 14, color: AppColors.ink))),
                        const SizedBox(width: 8),
                        Icon(Icons.north_west, size: 16, color: AppColors.primaryDark),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
