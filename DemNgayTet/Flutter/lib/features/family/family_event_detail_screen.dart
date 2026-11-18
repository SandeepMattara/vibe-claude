import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/db/app_database.dart';
import '../../core/l10n/vi_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'add_event_screen.dart';
import 'models/family_models.dart';
import 'widgets/share_card.dart';

class FamilyEventDetailScreen extends StatefulWidget {
  const FamilyEventDetailScreen({super.key, required this.event});

  final FamilyEvent event;

  @override
  State<FamilyEventDetailScreen> createState() => _FamilyEventDetailScreenState();
}

class _FamilyEventDetailScreenState extends State<FamilyEventDetailScreen> {
  late FamilyEvent _event;
  List<LedgerEntry> _ledger = [];
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _event = widget.event;
    _loadLedger();
  }

  Future<void> _loadLedger() async {
    final entries = await AppDatabase.instance.ledgerForEvent(_event.id);
    if (mounted) setState(() => _ledger = entries);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.confirmDelete),
        content: const Text(S.cannotUndo),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(S.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(S.delete, style: TextStyle(color: AppColors.bad))),
        ],
      ),
    );
    if (ok == true && mounted) {
      await AppDatabase.instance.deleteFamilyEvent(_event.id);
      Navigator.pop(context, 'deleted');
    }
  }

  Future<void> _edit() async {
    final result = await Navigator.push(context, MaterialPageRoute(
      builder: (_) => AddEventScreen(event: _event),
    ));
    if (result == true && mounted) {
      // Reload.
      final events = await AppDatabase.instance.eventsForDay(
        _event.solarDateInYear(DateTime.now().year) ?? DateTime.now(),
      );
      final updated = events.where((e) => e.id == _event.id).firstOrNull;
      if (updated != null && mounted) setState(() => _event = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = _event;
    final solarDate = e.solarDateInYear(DateTime.now().year);
    return Scaffold(
      appBar: AppBar(
        title: Text(e.title),
        actions: [
          if (e.generatedFrom == null) ...[
            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: _edit),
            IconButton(icon: const Icon(Icons.share_outlined), onPressed: () => ShareCard.share(context, event: e, solarDate: solarDate)),
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
          ],
        ],
      ),
      body: Column(
        children: [
          _header(e, solarDate),
          Row(
            children: [
              _tabBtn('Thông tin', 0),
              _tabBtn(S.checklist, 1),
              _tabBtn(S.ledger, 2),
            ],
          ),
          Expanded(child: IndexedStack(
            index: _tab,
            children: [
              _infoTab(e, solarDate),
              _checklistTab(e),
              _ledgerTab(),
            ],
          )),
        ],
      ),
    );
  }

  Widget _header(FamilyEvent e, DateTime? solarDate) => Container(
    padding: const EdgeInsets.all(20),
    color: e.type.color.withValues(alpha: .1),
    child: Row(
      children: [
        Container(
          width: 56, height: 56,
          decoration: BoxDecoration(color: e.type.color, borderRadius: BorderRadius.circular(14)),
          child: Icon(e.type.icon, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e.type.nameVi, style: AppText.caption),
              Text(e.title, style: AppText.h2.copyWith(fontSize: 20)),
              if (solarDate != null)
                Text(
                  '${solarDate.day}/${solarDate.month}/${solarDate.year}',
                  style: AppText.bodyStrong.copyWith(color: e.type.color),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tabBtn(String label, int idx) => Expanded(
    child: GestureDetector(
      onTap: () => setState(() => _tab = idx),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(
            color: _tab == idx ? AppColors.primaryDark : AppColors.line,
            width: _tab == idx ? 2 : 1,
          )),
        ),
        child: Text(label, textAlign: TextAlign.center, style: AppText.sans(size: 13, weight: _tab == idx ? FontWeight.w700 : FontWeight.w500)),
      ),
    ),
  );

  Widget _infoTab(FamilyEvent e, DateTime? solarDate) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _infoRow(Icons.calendar_today, 'Âm lịch', '${e.dateDay}/${e.dateMonth}${e.dateLeap ? ' nhuận' : ''}${e.dateYear != null ? '/${e.dateYear}' : ''}'),
      if (solarDate != null) _infoRow(Icons.event, 'Dương lịch', '${solarDate.day}/${solarDate.month}/${solarDate.year}'),
      if (e.timeHour != null) _infoRow(Icons.access_time, S.time, '${e.timeHour!.toString().padLeft(2,'0')}:${(e.timeMinute ?? 0).toString().padLeft(2,'0')}'),
      if (e.location != null) InkWell(
        onTap: () => launchUrl(Uri.parse('https://maps.google.com/?q=${Uri.encodeComponent(e.location!)}')),
        child: _infoRow(Icons.location_on_outlined, S.location, e.location!, trailing: const Icon(Icons.open_in_new, size: 16)),
      ),
      if (e.note != null) _infoRow(Icons.notes, S.note, e.note!),
      _infoRow(Icons.repeat, 'Lặp', e.repeatYearly ? 'Hằng năm' : 'Chỉ 1 lần'),
    ],
  );

  Widget _infoRow(IconData icon, String label, String value, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.inkMuted),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.caption),
          Text(value, style: AppText.bodyStrong.copyWith(fontSize: 14)),
        ]),
        if (trailing != null) ...[const Spacer(), trailing],
      ],
    ),
  );

  Widget _checklistTab(FamilyEvent e) {
    if (e.checklist.isEmpty) {
      return Center(child: Text('Chưa có checklist.', style: AppText.body));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: e.checklist.length,
      itemBuilder: (_, i) => ListTile(
        leading: const Icon(Icons.check_box_outline_blank),
        title: Text(e.checklist[i]),
      ),
    );
  }

  Widget _ledgerTab() => Column(
    children: [
      Expanded(
        child: _ledger.isEmpty
            ? Center(child: Text('Chưa có mục sổ mừng.', style: AppText.body))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _ledger.length,
                itemBuilder: (_, i) {
                  final e2 = _ledger[i];
                  final isGiven = e2.direction == 'given';
                  return ListTile(
                    leading: Icon(isGiven ? Icons.arrow_upward : Icons.arrow_downward,
                        color: isGiven ? AppColors.bad : AppColors.good),
                    title: Text(e2.personName),
                    subtitle: e2.note != null ? Text(e2.note!) : null,
                    trailing: Text(
                      '${isGiven ? '-' : '+'}${_fmtMoney(e2.amount)}',
                      style: AppText.bodyStrong.copyWith(color: isGiven ? AppColors.bad : AppColors.good),
                    ),
                  );
                },
              ),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Thêm mục'),
          onPressed: () => _addLedger(),
        ),
      ),
    ],
  );

  String _fmtMoney(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).round()}K';
    return v.toStringAsFixed(0);
  }

  Future<void> _addLedger() async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var direction = 'received';
    final noteCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => AlertDialog(
          title: const Text('Thêm mục sổ mừng'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên người')),
              TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Số tiền (VNĐ)')),
              Row(children: [
                ChoiceChip(label: const Text('Nhận'), selected: direction == 'received', onSelected: (_) => ss(() => direction = 'received')),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('Cho'), selected: direction == 'given', onSelected: (_) => ss(() => direction = 'given')),
              ]),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Ghi chú (tùy chọn)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(S.cancel)),
            TextButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                if (name.isEmpty || amount <= 0) return;
                final entry = LedgerEntry(
                  id: '${DateTime.now().millisecondsSinceEpoch}',
                  eventId: _event.id,
                  personName: name,
                  amount: amount,
                  direction: direction,
                  note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
                );
                await AppDatabase.instance.saveLedgerEntry(entry);
                if (mounted) {
                  Navigator.pop(ctx);
                  _loadLedger();
                }
              },
              child: const Text(S.save),
            ),
          ],
        ),
      ),
    );
  }
}
