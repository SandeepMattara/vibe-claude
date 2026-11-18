import 'package:flutter/material.dart';

import '../../core/db/app_database.dart';
import '../../core/l10n/vi_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'add_event_screen.dart';
import 'add_person_screen.dart';
import 'models/family_models.dart';
import '../../core/calendar/source_calendar_view.dart';
import '../../core/calendar/sources/family_source.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch Gia Đình'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Lịch'),
            Tab(text: 'Người thân'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          const _CalendarTab(),
          const _PersonsTab(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addSheet,
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _addSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.event),
              title: const Text(S.addFamilyEvent),
              onTap: () => Navigator.pop(ctx, 'event'),
            ),
            ListTile(
              leading: const Icon(Icons.person_add_outlined),
              title: const Text(S.addPerson),
              onTap: () => Navigator.pop(ctx, 'person'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'event') {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEventScreen()));
    } else {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddPersonScreen()));
    }
    setState(() {});
  }
}

// ── Calendar tab ──────────────────────────────────────────────────────────────

class _CalendarTab extends StatelessWidget {
  const _CalendarTab();

  @override
  Widget build(BuildContext context) {
    return SourceCalendarView(source: const FamilySource());
  }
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
    _load();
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
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddPersonScreen()));
                _load();
              },
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: _persons.length,
        itemBuilder: (_, i) => _PersonTile(person: _persons[i], onChanged: _load),
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person, required this.onChanged});

  final Person person;
  final VoidCallback onChanged;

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
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => AddPersonScreen(person: p)));
              onChanged();
            },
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
                onChanged();
              }
            },
          ),
        ],
      ),
    );
  }
}
