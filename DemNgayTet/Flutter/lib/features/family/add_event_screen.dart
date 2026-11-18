import 'package:flutter/material.dart';

import '../../core/db/app_database.dart';
import '../../core/l10n/vi_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'models/family_models.dart';

class AddEventScreen extends StatefulWidget {
  const AddEventScreen({super.key, this.event, this.initialDate});

  final FamilyEvent? event;
  final DateTime? initialDate;

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final _titleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  FamilyEventType _type = FamilyEventType.sinhNhat;
  String _calType = 'solar';
  int _day = 1, _month = 1;
  int? _year;
  bool _repeatYearly = true;
  int? _timeHour, _timeMinute;
  String? _personId;
  List<String> _checklist = [];
  final _checklistCtrl = TextEditingController();

  List<Person> _persons = [];

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    if (e != null) {
      _titleCtrl.text = e.title;
      _locationCtrl.text = e.location ?? '';
      _noteCtrl.text = e.note ?? '';
      _type = e.type;
      _calType = e.dateCalType;
      _day = e.dateDay;
      _month = e.dateMonth;
      _year = e.dateYear;
      _repeatYearly = e.repeatYearly;
      _timeHour = e.timeHour;
      _timeMinute = e.timeMinute;
      _personId = e.personId;
      _checklist = List.from(e.checklist);
    } else if (widget.initialDate != null) {
      _day = widget.initialDate!.day;
      _month = widget.initialDate!.month;
      _year = widget.initialDate!.year;
    }
    _loadPersons();
  }

  Future<void> _loadPersons() async {
    final persons = await AppDatabase.instance.allPersons();
    if (mounted) setState(() => _persons = persons);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _noteCtrl.dispose();
    _checklistCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập tiêu đề.')));
      return;
    }
    final id = widget.event?.id ?? '${DateTime.now().millisecondsSinceEpoch}';
    final e = FamilyEvent(
      id: id,
      type: _type,
      title: title,
      personId: _personId,
      dateCalType: _calType,
      dateDay: _day,
      dateMonth: _month,
      dateYear: _year,
      repeatYearly: _repeatYearly,
      timeHour: _timeHour,
      timeMinute: _timeMinute,
      location: _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim(),
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      checklist: _checklist,
    );
    await AppDatabase.instance.saveFamilyEvent(e);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event == null ? S.addFamilyEvent : 'Chỉnh sửa sự kiện'),
        actions: [
          TextButton(onPressed: _save, child: Text(S.save, style: AppText.sans(color: AppColors.primaryDark, weight: FontWeight.w700))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _typeSelector(),
          const SizedBox(height: 12),
          TextField(
            controller: _titleCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Tiêu đề', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          _dateRow(),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Lặp hằng năm', style: TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Switch(value: _repeatYearly, onChanged: (v) => setState(() => _repeatYearly = v)),
            ],
          ),
          const SizedBox(height: 8),
          _timeRow(),
          const SizedBox(height: 12),
          if (_persons.isNotEmpty) _personDropdown(),
          const SizedBox(height: 12),
          TextField(
            controller: _locationCtrl,
            decoration: const InputDecoration(labelText: S.location, border: OutlineInputBorder(), prefixIcon: Icon(Icons.location_on_outlined)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: S.note, border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          _checklistSection(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _typeSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: FamilyEventType.values.map((t) {
        final selected = t == _type;
        return FilterChip(
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(t.icon, size: 14, color: selected ? Colors.white : t.color),
              const SizedBox(width: 4),
              Text(t.nameVi),
            ],
          ),
          selected: selected,
          selectedColor: t.color,
          labelStyle: TextStyle(color: selected ? Colors.white : null, fontSize: 12),
          onSelected: (_) => setState(() => _type = t),
        );
      }).toList(),
    );
  }

  Widget _dateRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Ngày', style: TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            ChoiceChip(label: const Text('Dương'), selected: _calType == 'solar', onSelected: (_) => setState(() => _calType = 'solar')),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Âm'), selected: _calType == 'lunar', onSelected: (_) => setState(() => _calType = 'lunar')),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _numField('Ngày', _day, 1, 31, (v) => setState(() => _day = v))),
            const SizedBox(width: 8),
            Expanded(child: _numField('Tháng', _month, 1, 12, (v) => setState(() => _month = v))),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextFormField(
                initialValue: _year?.toString() ?? '',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Năm (trống = mọi năm)', border: OutlineInputBorder()),
                onChanged: (v) => setState(() => _year = v.isEmpty ? null : int.tryParse(v)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _timeRow() {
    final hasTime = _timeHour != null;
    return Row(
      children: [
        const Text('Giờ', style: TextStyle(fontWeight: FontWeight.w600)),
        const Spacer(),
        if (hasTime) ...[
          _numField('H', _timeHour!, 0, 23, (v) => setState(() => _timeHour = v)),
          const SizedBox(width: 6),
          const Text(':'),
          const SizedBox(width: 6),
          _numField('M', _timeMinute ?? 0, 0, 59, (v) => setState(() => _timeMinute = v)),
          const SizedBox(width: 8),
        ],
        TextButton(
          onPressed: () => setState(() { _timeHour = hasTime ? null : 8; _timeMinute = 0; }),
          child: Text(hasTime ? 'Xóa' : 'Thêm giờ'),
        ),
      ],
    );
  }

  Widget _personDropdown() => DropdownButtonFormField<String?>(
    value: _personId,
    decoration: const InputDecoration(labelText: 'Liên kết người thân', border: OutlineInputBorder()),
    items: [
      const DropdownMenuItem(value: null, child: Text('Không liên kết')),
      ..._persons.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.relation})'))),
    ],
    onChanged: (v) => setState(() => _personId = v),
  );

  Widget _checklistSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(S.checklist, style: AppText.bodyStrong),
      const SizedBox(height: 8),
      for (final item in _checklist)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.check_box_outline_blank, size: 20),
          title: Text(item),
          trailing: IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => setState(() => _checklist.remove(item)),
          ),
        ),
      Row(
        children: [
          Expanded(child: TextField(
            controller: _checklistCtrl,
            decoration: const InputDecoration(hintText: 'Thêm mục...', border: OutlineInputBorder()),
            onSubmitted: (v) {
              final t = v.trim();
              if (t.isNotEmpty) setState(() { _checklist.add(t); _checklistCtrl.clear(); });
            },
          )),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: () {
              final t = _checklistCtrl.text.trim();
              if (t.isNotEmpty) setState(() { _checklist.add(t); _checklistCtrl.clear(); });
            },
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    ],
  );

  Widget _numField(String label, int value, int min, int max, ValueChanged<int> onChanged) =>
    SizedBox(
      width: 70,
      child: TextFormField(
        initialValue: value.toString(),
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        onChanged: (v) {
          final n = int.tryParse(v);
          if (n != null && n >= min && n <= max) onChanged(n);
        },
      ),
    );
}
