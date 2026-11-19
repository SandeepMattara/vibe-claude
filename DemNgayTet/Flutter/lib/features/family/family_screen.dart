import 'package:flutter/material.dart';

import '../../core/db/app_database.dart';
import '../../core/l10n/vi_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'add_event_screen.dart';
import 'add_person_screen.dart';
import 'models/family_models.dart';
import '../../core/calendar/event_source.dart';
import '../../core/calendar/source_calendar_view.dart';
import '../../core/calendar/sources/family_source.dart';

/// Nội dung lịch Gia đình trong tab Lịch âm: lịch tháng + danh sách người thân.
class FamilyCalendarBody extends StatefulWidget {
  const FamilyCalendarBody({super.key, required this.accentColor, this.onSelectedChanged});

  final Color accentColor;
  final ValueChanged<DateTime>? onSelectedChanged;

  @override
  State<FamilyCalendarBody> createState() => _FamilyCalendarBodyState();
}

class _FamilyCalendarBodyState extends State<FamilyCalendarBody> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _tab,
          labelColor: widget.accentColor,
          indicatorColor: widget.accentColor,
          tabs: const [Tab(text: 'Lịch'), Tab(text: 'Người thân')],
        ),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              SourceCalendarView(
                source: const FamilySource(),
                accentColor: widget.accentColor,
                onSelectedChanged: widget.onSelectedChanged,
              ),
              const _PersonsTab(),
            ],
          ),
        ),
      ],
    );
  }
}

/// Mở form thêm sự kiện gia đình; lưu xong báo các màn lịch + widget cập nhật.
Future<void> openAddFamilyEvent(BuildContext context, {DateTime? date}) async {
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => AddEventScreen(initialDate: date)),
  );
  if (saved == true) CalendarData.notify();
}

Future<void> openAddPerson(BuildContext context, {Person? person}) async {
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => AddPersonScreen(person: person)),
  );
  if (saved == true) CalendarData.notify();
}

// ── Persons tab ───────────────────────────────────────────────────────────────

class _PersonsTab extends StatefulWidget {
  const _PersonsTab();

  @override
  State<_PersonsTab> createState() => _PersonsTabState();
}

class _PersonsTabState extends State<_PersonsTab> {
  List<Person> _persons = [];

  @override
  void initState() {
    super.initState();
    CalendarData.changed.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    CalendarData.changed.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final p = await AppDatabase.instance.allPersons();
    if (mounted) setState(() => _persons = p);
  }

  @override
  Widget build(BuildContext context) {
    if (_persons.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.people_outline, size: 64),
            const SizedBox(height: 12),
            Text('Chưa có người thân nào.', style: AppText.body),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.person_add_outlined),
              label: const Text(S.addPerson),
              onPressed: () => openAddPerson(context),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: _persons.length,
        padding: const EdgeInsets.only(bottom: 96),
        itemBuilder: (_, i) => _PersonTile(person: _persons[i]),
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final p = person;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.primaryDark.withValues(alpha: .15),
        child: Text(p.name[0], style: AppText.sans(weight: FontWeight.w700, color: AppColors.primaryDark)),
      ),
      title: Text(p.name, style: AppText.bodyStrong),
      subtitle: Text('${p.relation}${p.saintName != null ? ' · ${p.saintName}' : ''}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => openAddPerson(context, person: p),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline, size: 20, color: AppColors.bad),
            onPressed: () async {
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
              if (ok == true) {
                await AppDatabase.instance.deletePerson(p.id);
                CalendarData.notify();
              }
            },
          ),
        ],
      ),
    );
  }
}
