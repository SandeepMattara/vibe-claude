import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/tuvi_models.dart';
import '../data/tuvi_session.dart';
import '../engine/chart_source.dart';
import 'tuvi_widgets.dart';

/// Biểu mẫu "Nhập thông tin sinh" của web (home.html `#birthForm`; app.js `initForm`,
/// `getBirth`, sự kiện submit; birth-form.js `initBirthGuidance`).
class BirthForm extends StatefulWidget {
  const BirthForm({super.key, this.onDone});

  /// Gọi sau khi lập lá số thành công.
  final VoidCallback? onDone;

  @override
  State<BirthForm> createState() => _BirthFormState();
}

class _BirthFormState extends State<BirthForm> {
  final _session = TuViSession.instance;
  final _name = TextEditingController();
  final _place = TextEditingController();

  int? _day, _month, _year, _hour, _minute;
  String _gender = 'female';
  String _calendar = 'solar';
  bool _leap = false;
  bool _confirmed = false;
  bool _busy = false;
  String _message = '';
  bool _isError = false;
  int _request = 0;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSession);
    _session.load();
    _onSession();
  }

  @override
  void dispose() {
    _request++;
    _session.removeListener(_onSession);
    _name.dispose();
    _place.dispose();
    super.dispose();
  }

  // Phần thêm của app: điền sẵn lần nhập gần nhất (web không lưu gì).
  void _onSession() {
    if (_prefilled) return;
    final last = _session.input ?? _session.lastInput;
    if (last == null) return;
    _prefilled = true;
    _fill(last, notify: false);
    if (mounted) setState(() {});
  }

  void _fill(BirthInput b, {bool notify = true}) {
    _name.text = b.name;
    _place.text = b.birthplace;
    _day = b.day;
    _month = b.month;
    _year = b.year;
    _hour = b.hour;
    _minute = b.minute;
    _gender = b.gender;
    _calendar = b.calendar;
    _leap = b.calendar == 'lunar' && b.leapMonth;
    _confirmed = false; // lời xác nhận múi giờ luôn phải do người dùng tự đánh dấu
    if (notify) {
      setState(() {
        _message = 'Đã điền hồ sơ đã lưu. Kiểm tra lại, xác nhận múi giờ rồi bấm Lập lá số ngay.';
        _isError = false;
      });
    }
  }

  /// `updateDays`: ngày vượt quá số ngày của tháng thì bỏ chọn và báo, không tự đổi sang ngày khác.
  bool _checkDay() {
    final limit = birthDayLimit(_calendar, _year, _month);
    if (_day != null && _day! > limit) {
      _day = null;
      _message = 'Ngày vừa chọn không có trong tháng này. Hãy chọn lại ngày sinh; website không tự đổi sang ngày khác.';
      _isError = false;
      return true;
    }
    return false;
  }

  void _changed({bool date = false}) {
    setState(() {
      if (date && _checkDay()) return;
      if (_session.hasChart) {
        _message = 'Thông tin nhập đã thay đổi. Bấm Lập lá số để tính lại; các kết quả hiện có vẫn thuộc lần lập trước.';
        _isError = false;
      }
    });
  }

  void _fail(String text) => setState(() {
        _message = text;
        _isError = true;
      });

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    // Web để trình duyệt chặn các ô `required`; app tự báo bằng chữ.
    if (_day == null || _month == null || _year == null || _hour == null || _minute == null) {
      return _fail('Hãy chọn đủ ngày, tháng, năm, giờ và phút sinh.');
    }
    if (!_confirmed) {
      return _fail('Hãy đánh dấu xác nhận giờ sinh đã nhập là giờ tại Việt Nam (UTC+7).');
    }
    final name = _name.text.trim(), place = _place.text.trim();
    final input = BirthInput(
      name: name.length > 100 ? name.substring(0, 100) : name,
      day: _day!,
      month: _month!,
      year: _year!,
      hour: _hour!,
      minute: _minute!,
      gender: _gender,
      birthplace: place.length > 150 ? place.substring(0, 150) : place,
      calendar: _calendar,
      leapMonth: _calendar == 'lunar' && _leap,
    );
    final request = ++_request;
    setState(() {
      _busy = true;
      _isError = false;
      _message = 'Đang lập 12 cung và 4 trụ từ thư viện…';
    });
    try {
      final chart = await ChartSource.instance.compute(input);
      if (request != _request || !mounted) return;
      // Tên và nơi sinh chỉ gắn vào kết quả để hiển thị, không gửi đi.
      final birth = (chart['birth'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
      birth['name'] = input.name;
      birth['birthplace'] = input.birthplace;
      chart['birth'] = birth;
      _session.setChart(chart, input);
      setState(() => _message = 'Đã lập lá số. Mã đối chiếu: ${chart['checksum']}');
      widget.onDone?.call();
    } catch (e) {
      if (request != _request || !mounted) return;
      _fail(e is TuViException ? e.message : 'Không lập được lá số. Hãy thử lại.');
    } finally {
      if (request == _request && mounted) setState(() => _busy = false);
    }
  }

  List<PickOption<int>> _range(int min, int max, {bool pad = false, bool reverse = false}) {
    final list = [for (var n = min; n <= max; n++) PickOption(n, pad ? pad2(n) : '$n')];
    return reverse ? list.reversed.toList() : list;
  }

  @override
  Widget build(BuildContext context) {
    final lunar = _calendar == 'lunar';
    final dayLimit = birthDayLimit(_calendar, _year, _month);
    final hours = [
      for (var h = 0; h <= 23; h++)
        // Web khoá giờ 23 vì chưa hỗ trợ quy tắc đổi ngày của giờ Tý muộn.
        h == 23 ? const PickOption(23, '23 — chưa hỗ trợ quy tắc đổi ngày', enabled: false) : PickOption(h, pad2(h)),
    ];

    Widget pick(String label, int? value, List<PickOption<int>> options, void Function(int?) set, {bool date = false}) =>
        PickField<int>(
          label: label,
          required: true,
          allowClear: true,
          value: value,
          options: options,
          onChanged: (v) {
            set(v);
            _changed(date: date);
          },
        );

    final dateFields = [
      pick('Ngày sinh', _day, _range(1, dayLimit), (v) => _day = v),
      pick('Tháng sinh', _month, _range(1, 12), (v) => _month = v, date: true),
      pick('Năm sinh', _year, _range(1900, 2100, reverse: true), (v) => _year = v, date: true),
      pick('Giờ sinh', _hour, hours, (v) => _hour = v),
      pick('Phút sinh', _minute, _range(0, 59, pad: true), (v) => _minute = v),
    ];

    return LayoutBuilder(builder: (context, box) {
      // Web: lưới 5 cột trên màn rộng; hẹp thì 3 + 2.
      final perRow = box.maxWidth >= 560 ? 5 : 3;
      const gap = 10.0;
      final width = (box.maxWidth - gap * (perRow - 1)) / perRow;
      final half = box.maxWidth >= 480 ? (box.maxWidth - gap) / 2 : box.maxWidth;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            maxLength: 100,
            autocorrect: false,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => _changed(),
            style: AppText.sans(size: 15.5, weight: FontWeight.w600),
            decoration: tuviInputDecoration('Họ và tên (không bắt buộc)', hint: 'Nhập tên nếu muốn xuất trên lá số')
                .copyWith(counterText: ''),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: gap,
            runSpacing: 14,
            children: [for (final f in dateFields) SizedBox(width: perRow == 5 ? width : (dateFields.indexOf(f) < 3 ? width : half), child: f)],
          ),
          const SizedBox(height: 14),
          Wrap(spacing: gap, runSpacing: 14, children: [
            SizedBox(
              width: half,
              child: PickField<String>(
                label: 'Giới tính',
                required: true,
                value: _gender,
                options: const [PickOption('female', 'Nữ'), PickOption('male', 'Nam')],
                onChanged: (v) {
                  _gender = v ?? 'female';
                  _changed();
                },
              ),
            ),
            SizedBox(
              width: half,
              child: TextField(
                controller: _place,
                maxLength: 150,
                autocorrect: false,
                onChanged: (_) => _changed(),
                style: AppText.sans(size: 15.5, weight: FontWeight.w600),
                decoration: tuviInputDecoration('Nơi sinh (chỉ hiển thị trên báo cáo)', hint: 'Ví dụ: Bình Dương, Việt Nam')
                    .copyWith(counterText: ''),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceBar<String>(
                value: _calendar,
                options: const [('solar', 'Dương lịch'), ('lunar', 'Âm lịch')],
                onChanged: (v) {
                  _calendar = v;
                  if (v != 'lunar') _leap = false;
                  _changed(date: true);
                },
              ),
              _Check(
                value: _leap,
                enabled: lunar,
                label: 'Tháng nhuận',
                onChanged: (v) {
                  _leap = v;
                  _changed();
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text('Áp dụng giờ UTC+7 cố định; chưa hiệu chỉnh múi giờ lịch sử', style: AppText.caption),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceWarm,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            padding: const EdgeInsets.fromLTRB(2, 2, 12, 2),
            child: _Check(
              value: _confirmed,
              label:
                  'Tôi xác nhận giờ sinh đã nhập là giờ tại Việt Nam (UTC+7). Nếu sinh ngoài múi giờ này, cần quy đổi chính xác trước khi xem.',
              onChanged: (v) => setState(() => _confirmed = v),
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Lập lá số ngay',
            icon: Icons.auto_awesome,
            large: true,
            expand: true,
            loading: _busy,
            onPressed: _submit,
          ),
          if (_message.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _message,
                  style: AppText.sans(size: 14, weight: FontWeight.w600, color: _isError ? AppColors.bad : AppColors.inkSoft),
                ),
              ),
            ),
          ListenableBuilder(
            listenable: _session,
            builder: (context, _) {
              if (_session.profiles.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hồ sơ đã lưu trên máy này', style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.inkSoft)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final p in _session.profiles)
                      InputChip(
                        label: Text(p.label, overflow: TextOverflow.ellipsis),
                        labelStyle: AppText.sans(size: 13, weight: FontWeight.w600),
                        backgroundColor: AppColors.surface,
                        side: BorderSide(color: AppColors.lineStrong),
                        deleteIconColor: AppColors.inkMuted,
                        deleteButtonTooltipMessage: 'Xóa hồ sơ',
                        onPressed: () => _fill(p),
                        onDeleted: () => _session.removeProfile(p),
                      ),
                  ]),
                ]),
              );
            },
          ),
        ],
      );
    });
  }
}

/// Ô đánh dấu có nhãn, cả dòng đều bấm được (vùng chạm ≥ 44pt).
class _Check extends StatelessWidget {
  const _Check({required this.value, required this.label, required this.onChanged, this.enabled = true});

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: enabled ? () => onChanged(!value) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Checkbox(
            value: value,
            onChanged: enabled ? (v) => onChanged(v ?? false) : null,
            activeColor: AppColors.primaryDeep,
            checkColor: AppColors.surface,
            side: BorderSide(color: AppColors.lineStrong, width: 1.6),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                label,
                style: AppText.sans(size: 14, weight: FontWeight.w600, color: enabled ? AppColors.ink : AppColors.inkMuted, height: 1.4),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Trang riêng chứa biểu mẫu — nơi các trang "Cần lập lá số trước" đưa người dùng tới.
class BirthFormScreen extends StatelessWidget {
  const BirthFormScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Lập lá số',
      reading: true,
      children: [
        const PageIntro(
          eyebrow: 'Tử Vi Đẩu Số · Bát Tự',
          title: 'Nhập thông tin sinh',
          description: 'Hệ thống tính sao từ thư viện, không tự suy đoán',
        ),
        const SizedBox(height: 18),
        // Lập xong thì quay về trang đã gọi; trang đó tự hiện nội dung theo lá số mới.
        AppCard(child: BirthForm(onDone: () => Navigator.of(context).maybePop())),
      ],
    );
  }
}
