// Màn "Tử vi Bính Ngọ 2026" — clone trang https://locdaunam.com/tu-vi-2026.
// Nguồn giao diện + kiểm tra form: chunk `2cuyolz085aov.js` (module 87994).
// Khác web: KHÔNG gọi máy chủ AI, không hạn mức, không thanh toán — lời luận giải
// ghép theo luật ngay trên máy từ `assets/tuvi_2026/predictions.json`
// (xem `logic/tuvi_2026_composer.dart`), nên chạy offline và miễn phí.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/tuvi_2026_store.dart';
import 'logic/tuvi_2026_composer.dart';
import 'logic/tuvi_2026_logic.dart';
import 'widgets/reading_text.dart';

class TuVi2026Screen extends StatefulWidget {
  const TuVi2026Screen({super.key});

  @override
  State<TuVi2026Screen> createState() => _TuVi2026ScreenState();
}

class _TuVi2026ScreenState extends State<TuVi2026Screen> {
  late final Future<TuVi2026Content> _content = TuVi2026Content.load();
  final _name = TextEditingController();
  final _year = TextEditingController();
  final _scroll = ScrollController();

  String _gender = 'male';
  bool _loading = false;
  String _error = '';
  TuViReading? _result;

  /// Tên + năm sinh của kết quả đang hiển thị (không đổi theo ô nhập).
  String _resultName = '';
  int _resultYear = 0;

  @override
  void initState() {
    super.initState();
    // Nút gửi chỉ bật khi đã nhập tên và năm (như `disabled:!e||!p||v` trên web).
    _name.addListener(_refresh);
    _year.addListener(_refresh);
    _restore();
  }

  void _refresh() => setState(() {});

  /// Mở lại màn hình thì hiện kết quả lần trước, giống web đọc localStorage.
  Future<void> _restore() async {
    final saved = await TuViSavedReading.load();
    if (saved == null || !mounted) return;
    setState(() {
      _name.text = saved.name;
      _year.text = '${saved.year}';
      _gender = saved.gender;
      _resultName = saved.name;
      _resultYear = saved.year;
      _result = saved.result;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit(TuVi2026Content content) async {
    if (_loading) return;
    final year = tuViValidate(_name.text, _year.text);
    if (year == null) {
      setState(() => _error = tuViInvalidInputMessage);
      return;
    }
    FocusScope.of(context).unfocus();
    final name = _name.text.trim();
    final gender = _gender;
    setState(() {
      _error = '';
      _loading = true;
    });
    try {
      // Ghép xong tức thì; giữ một nhịp "đang phân tích" ngắn cho giống trải nghiệm web.
      await Future<void>.delayed(const Duration(milliseconds: 900));
      final composed = composeTuVi2026(content.predictions, name: name, year: year, gender: gender);
      // Qua cùng bước kiểm tra như dữ liệu máy chủ của web.
      final result = TuViReading.fromJson(composed.toJson());
      await TuViSavedReading(name: name, year: year, gender: gender, result: result).save();
      if (!mounted) return;
      setState(() {
        _resultName = name;
        _resultYear = year;
        _result = result;
      });
      if (_scroll.hasClients && !Responsive.isWide(context)) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = tuViLoadFailedMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _reset() {
    setState(() => _result = null);
    TuViSavedReading.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tử vi Bính Ngọ 2026')),
      body: SafeArea(
        top: false,
        child: FutureBuilder<TuVi2026Content>(
          future: _content,
          builder: (context, snap) {
            if (snap.hasError) {
              return const Center(
                child: Padding(padding: EdgeInsets.all(24), child: ErrorRetry(message: tuViLoadFailedMessage)),
              );
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return _body(context, snap.data!);
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, TuVi2026Content content) {
    final heading = _Heading(content: content);
    final about = _About(content: content);
    final main = AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      child: _result == null
          ? KeyedSubtree(key: const ValueKey('form'), child: _form(context, content))
          : KeyedSubtree(
              key: const ValueKey('result'),
              child: _ResultView(
                name: _resultName,
                year: _resultYear,
                result: _result!,
                disclaimer: content.disclaimer,
                onReset: _reset,
              ),
            ),
    );

    // iPad ngang: giới thiệu bên trái, form/kết quả bên phải. Còn lại: một cột đọc 720.
    if (Responsive.isWide(context)) {
      return SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.only(top: 24, bottom: 40),
        child: ContentFrame(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [heading, const SizedBox(height: 28), about],
                ),
              ),
              const SizedBox(width: 36),
              Expanded(flex: 7, child: main),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.only(top: 16, bottom: 40),
      child: ContentFrame.reading(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [heading, const SizedBox(height: 24), main, const SizedBox(height: 28), about],
        ),
      ),
    );
  }

  // ───────────────────────── Form ─────────────────────────

  Widget _form(BuildContext context, TuVi2026Content content) {
    final tablet = Responsive.isTablet(context);
    final nameField = _LabeledField(
      icon: Icons.person_outline,
      label: 'Họ và tên',
      child: TextField(
        controller: _name,
        maxLength: tuViMaxNameLength,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        style: AppText.sans(size: 16, weight: FontWeight.w600),
        decoration: _decoration('Ví dụ: Nguyễn Văn An'),
      ),
    );
    final yearField = _LabeledField(
      icon: Icons.calendar_today_outlined,
      label: 'Năm sinh (Dương lịch)',
      child: TextField(
        controller: _year,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(content),
        style: AppText.sans(size: 16, weight: FontWeight.w600),
        decoration: _decoration('Ví dụ: 1995'),
      ),
    );

    return AppCard(
      padding: EdgeInsets.all(tablet ? 32 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, c) {
            // Hai ô cạnh nhau khi đủ rộng (sm:grid-cols-2 trên web).
            if (c.maxWidth >= 480) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameField),
                  const SizedBox(width: 20),
                  Expanded(child: yearField),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [nameField, const SizedBox(height: 20), yearField],
            );
          }),
          const SizedBox(height: 22),
          Text('GIỚI TÍNH', style: _labelStyle),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _GenderButton(
                  label: 'Nam Giới',
                  selected: _gender == 'male',
                  onTap: () => setState(() => _gender = 'male'),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _GenderButton(
                  label: 'Nữ Giới',
                  selected: _gender == 'female',
                  onTap: () => setState(() => _gender = 'female'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(content.formNote, style: AppText.sans(size: 14, color: AppColors.inkSoft)),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Text(_error, style: AppText.sans(size: 14, weight: FontWeight.w600, color: AppColors.bad)),
            ),
          ],
          const SizedBox(height: 22),
          PrimaryButton(
            label: _loading ? 'Đang phân tích vận mệnh...' : 'Luận Giải Vận Mệnh',
            icon: Icons.receipt_long_outlined,
            loading: _loading,
            expand: true,
            large: true,
            onPressed: _name.text.isEmpty || _year.text.isEmpty ? null : () => _submit(content),
          ),
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surfaceWarm,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.offline_bolt_outlined, size: 16, color: AppColors.primaryDark),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Miễn phí · luận giải ngay trên máy, không cần mạng',
                      style: AppText.sans(size: 12.5, weight: FontWeight.w600, color: AppColors.primaryDark),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static TextStyle get _labelStyle =>
      AppText.sans(size: 12, weight: FontWeight.w700, color: AppColors.inkSoft, spacing: 1.2, height: 1.3);

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        counterText: '',
        fillColor: AppColors.bg,
        hintStyle: AppText.sans(size: 16, color: AppColors.inkMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.icon, required this.label, required this.child});

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: AppColors.primaryDeep),
            const SizedBox(width: 8),
            Flexible(child: Text(label.toUpperCase(), style: _TuVi2026ScreenState._labelStyle)),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _GenderButton extends StatelessWidget {
  const _GenderButton({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.primaryDeep : AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Text(
              label,
              style: AppText.sans(
                size: 15,
                weight: FontWeight.w700,
                color: selected ? AppColors.onPrimary : AppColors.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Đầu trang: nhãn, tiêu đề, dấu triện "Mệnh", mô tả và tranh minh hoạ.
class _Heading extends StatelessWidget {
  const _Heading({required this.content});

  final TuVi2026Content content;

  @override
  Widget build(BuildContext context) {
    final art = Responsive.value(context, phone: 84.0, tablet: 150.0, wide: 120.0);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: PageIntro(
            eyebrow: content.eyebrow,
            title: content.title,
            description: content.description,
            trailing: Transform.rotate(
              angle: -.09,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.tetRed, width: 2),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(content.seal, style: AppText.serif(size: 13, color: AppColors.tetRed, height: 1.3)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.asset(
            '${TuVi2026Content.assetDir}/tu_vi_art.webp',
            width: art,
            height: art,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
      ],
    );
  }
}

class _About extends StatelessWidget {
  const _About({required this.content});

  final TuVi2026Content content;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(content.aboutTitle, style: AppText.serif(size: 17, color: AppColors.inkSoft)),
        const SizedBox(height: 10),
        for (final (i, p) in content.aboutParagraphs.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          Text(p, style: AppText.sans(size: 13.5, color: AppColors.inkMuted, height: 1.65)),
        ],
      ],
    );
  }
}

/// Kết quả: tên + tuổi, điểm may (sao), tổng quan và 3 mục chi tiết — bố cục như web.
class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.name,
    required this.year,
    required this.result,
    required this.disclaimer,
    required this.onReset,
  });

  final String name;
  final int year;
  final TuViReading result;
  final String disclaimer;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    // Đoạn đầu của "general" là câu tóm lược — web in nghiêng trong ngoặc kép.
    final cut = result.general.indexOf('\n\n');
    final lead = cut < 0 ? result.general : result.general.substring(0, cut);
    final rest = cut < 0 ? '' : result.general.substring(cut + 2);
    final body = AppText.sans(size: 14.5, color: AppColors.inkSoft, height: 1.65);
    final tags = [result.relation, if (result.napAm != null) 'Mệnh ${result.napAm}', if (result.star != null) 'Sao ${result.star}']
        .whereType<String>()
        .toList();

    final stars = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(color: AppColors.surfaceWarm, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'ĐIỂM MAY:',
            style: AppText.sans(size: 12, weight: FontWeight.w700, color: AppColors.primaryDark, height: 1.2),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: '${result.stars} trên 5 sao',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 5; i++)
                  Icon(
                    i < result.stars ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 20,
                    color: i < result.stars ? AppColors.primary : AppColors.lineStrong,
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: AppText.serif(size: tablet ? 30 : 24, color: AppColors.ink)),
        const SizedBox(height: 4),
        Text(
          'Tuổi ${result.zodiac} · ${tuViLunarAge(year)} tuổi âm',
          style: AppText.sans(size: 14, color: AppColors.inkSoft),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: EdgeInsets.all(tablet ? 30 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(builder: (context, c) {
                if (c.maxWidth >= 480) {
                  return Row(children: [Expanded(child: who), const SizedBox(width: 16), stars]);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [who, const SizedBox(height: 14), stars],
                );
              }),
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in tags)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: AppColors.lineStrong),
                        ),
                        child: Text(
                          t,
                          style: AppText.sans(size: 12, weight: FontWeight.w600, color: AppColors.primaryDark, height: 1.3),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 20),
              _Section(
                title: 'Tổng Quan Năm 2026',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '"$lead"',
                      style: AppText.serif(
                        size: 16,
                        weight: FontWeight.w500,
                        style: FontStyle.italic,
                        height: 1.6,
                      ),
                    ),
                    if (rest.isNotEmpty) ...[const SizedBox(height: 12), ReadingText(rest, style: body)],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(builder: (context, c) {
                final career = _Section(
                  title: 'Công Danh & Sự Nghiệp',
                  child: ReadingText(result.career, style: body),
                );
                final love = _Section(
                  title: 'Tình Duyên & Gia Đạo',
                  child: ReadingText(result.love, style: body),
                );
                // md:grid-cols-2 trên web.
                if (c.maxWidth >= 640) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Expanded(child: career), const SizedBox(width: 14), Expanded(child: love)],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [career, const SizedBox(height: 14), love],
                );
              }),
              const SizedBox(height: 14),
              _Section(
                title: 'Sức Khỏe & Bình An',
                icon: Icons.monitor_heart_outlined,
                child: ReadingText(result.health, style: body),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DisclaimerNote(disclaimer),
        const SizedBox(height: 16),
        GhostButton(label: 'Xem cho người khác', expand: true, onPressed: onReset),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.icon});

  final String title;
  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: AppColors.primaryDark), const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  title.toUpperCase(),
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w700,
                    color: AppColors.primaryDark,
                    spacing: 1.1,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
