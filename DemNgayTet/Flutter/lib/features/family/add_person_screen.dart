import 'package:flutter/material.dart';

import '../../core/db/app_database.dart';
import '../../core/l10n/vi_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'models/family_models.dart';

class AddPersonScreen extends StatefulWidget {
  const AddPersonScreen({super.key, this.person});

  final Person? person;

  @override
  State<AddPersonScreen> createState() => _AddPersonScreenState();
}

class _AddPersonScreenState extends State<AddPersonScreen> {
  final _nameCtrl = TextEditingController();
  final _saintCtrl = TextEditingController();
  final _dharmaCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _relation = S.relFather;

  bool _hasBirth = false;
  String _birthCalType = 'solar';
  int _birthDay = 1, _birthMonth = 1, _birthYear = 1990;

  bool _hasDeath = false;
  String _deathCalType = 'solar';
  int _deathDay = 1, _deathMonth = 1, _deathYear = 2000;

  static const _relations = [
    S.relSelf, S.relSpouse, S.relFather, S.relMother, S.relChild,
    S.relGrandpaM, S.relGrandmaM, S.relGrandpaF, S.relGrandmaF,
    S.relSibling, S.relUncle, S.relAunt, S.relOther,
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.person;
    if (p != null) {
      _nameCtrl.text = p.name;
      _saintCtrl.text = p.saintName ?? '';
      _dharmaCtrl.text = p.dharmaName ?? '';
      _noteCtrl.text = p.note ?? '';
      _relation = p.relation;
      if (p.birthDay != null) {
        _hasBirth = true;
        _birthCalType = p.birthCalType ?? 'solar';
        _birthDay = p.birthDay!;
        _birthMonth = p.birthMonth!;
        _birthYear = p.birthYear ?? 1990;
      }
      if (p.deathDay != null) {
        _hasDeath = true;
        _deathCalType = p.deathCalType ?? 'solar';
        _deathDay = p.deathDay!;
        _deathMonth = p.deathMonth!;
        _deathYear = p.deathYear ?? 2000;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _saintCtrl.dispose();
    _dharmaCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập tên.')));
      return;
    }
    final id = widget.person?.id ?? '${DateTime.now().millisecondsSinceEpoch}';
    final p = Person(
      id: id,
      name: name,
      relation: _relation,
      saintName: _saintCtrl.text.trim().isEmpty ? null : _saintCtrl.text.trim(),
      dharmaName: _dharmaCtrl.text.trim().isEmpty ? null : _dharmaCtrl.text.trim(),
      birthCalType: _hasBirth ? _birthCalType : null,
      birthDay: _hasBirth ? _birthDay : null,
      birthMonth: _hasBirth ? _birthMonth : null,
      birthYear: _hasBirth ? _birthYear : null,
      deathCalType: _hasDeath ? _deathCalType : null,
      deathDay: _hasDeath ? _deathDay : null,
      deathMonth: _hasDeath ? _deathMonth : null,
      deathYear: _hasDeath ? _deathYear : null,
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    );
    await AppDatabase.instance.savePerson(p);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.person == null ? S.addPerson : 'Chỉnh sửa người thân'),
        actions: [
          TextButton(onPressed: _save, child: Text(S.save, style: AppText.sans(color: AppColors.primaryDark, weight: FontWeight.w700))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(_nameCtrl, S.name, autofocus: true),
          const SizedBox(height: 10),
          _dropdown(S.relation, _relations, _relation, (v) => setState(() => _relation = v!)),
          const SizedBox(height: 10),
          _field(_saintCtrl, '${S.saintName} (tùy chọn, Công Giáo)'),
          const SizedBox(height: 10),
          _field(_dharmaCtrl, '${S.dharmaName} (tùy chọn, Phật giáo)'),
          const SizedBox(height: 20),
          _dateSection(
            label: S.birthDate,
            enabled: _hasBirth,
            onToggle: (v) => setState(() => _hasBirth = v),
            calType: _birthCalType,
            day: _birthDay,
            month: _birthMonth,
            year: _birthYear,
            onCalType: (v) => setState(() => _birthCalType = v),
            onDay: (v) => setState(() => _birthDay = v),
            onMonth: (v) => setState(() => _birthMonth = v),
            onYear: (v) => setState(() => _birthYear = v),
          ),
          const SizedBox(height: 16),
          _dateSection(
            label: S.deathDate,
            enabled: _hasDeath,
            onToggle: (v) => setState(() => _hasDeath = v),
            calType: _deathCalType,
            day: _deathDay,
            month: _deathMonth,
            year: _deathYear,
            onCalType: (v) => setState(() => _deathCalType = v),
            onDay: (v) => setState(() => _deathDay = v),
            onMonth: (v) => setState(() => _deathMonth = v),
            onYear: (v) => setState(() => _deathYear = v),
          ),
          const SizedBox(height: 10),
          _field(_noteCtrl, S.note, maxLines: 3),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String hint, {bool autofocus = false, int maxLines = 1}) =>
    TextField(
      controller: ctrl,
      autofocus: autofocus,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: hint,
        border: const OutlineInputBorder(),
      ),
    );

  Widget _dropdown(String label, List<String> items, String value, ValueChanged<String?> onChanged) =>
    DropdownButtonFormField<String>(
      value: items.contains(value) ? value : items.first,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: onChanged,
    );

  Widget _dateSection({
    required String label,
    required bool enabled,
    required ValueChanged<bool> onToggle,
    required String calType,
    required int day, required int month, required int year,
    required ValueChanged<String> onCalType,
    required ValueChanged<int> onDay,
    required ValueChanged<int> onMonth,
    required ValueChanged<int> onYear,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: AppText.bodyStrong),
            const Spacer(),
            Switch(value: enabled, onChanged: onToggle),
          ],
        ),
        if (enabled) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              ChoiceChip(label: const Text('Dương'), selected: calType == 'solar', onSelected: (_) => onCalType('solar')),
              const SizedBox(width: 8),
              ChoiceChip(label: const Text('Âm'), selected: calType == 'lunar', onSelected: (_) => onCalType('lunar')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _numField('Ngày', day, 1, 31, onDay)),
              const SizedBox(width: 8),
              Expanded(child: _numField('Tháng', month, 1, 12, onMonth)),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: _numField('Năm', year, 1800, 2100, onYear)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _numField(String label, int value, int min, int max, ValueChanged<int> onChanged) =>
    TextFormField(
      initialValue: value.toString(),
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      onChanged: (v) {
        final n = int.tryParse(v);
        if (n != null && n >= min && n <= max) onChanged(n);
      },
    );
}
