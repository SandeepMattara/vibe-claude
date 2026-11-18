import 'package:shared_preferences/shared_preferences.dart';

// Interface — swap implementation when GioThanhLe API is confirmed.
abstract class LectionaryProvider {
  String? getReference(DateTime date);
}

/// Demo provider with hardcoded references for 2025-11.
/// Replace with API-backed implementation once GioThanhLe API terms confirmed.
class DemoLectionaryProvider implements LectionaryProvider {
  static final _refs = <String, String>{
    '2025-11-30': 'Mt 4,18-22',
    '2025-12-01': 'Lc 10,21-24',
    '2025-12-07': 'Mt 18,12-14',
    '2025-12-08': 'Lc 1,26-38',
    '2025-12-14': 'Ga 1,6-8.19-28',
    '2025-12-21': 'Lc 1,39-45',
    '2025-12-24': 'Lc 1,67-79',
    '2025-12-25': 'Ga 1,1-18',
    '2026-01-01': 'Lc 2,16-21',
    '2026-01-06': 'Mt 2,1-12',
  };

  @override
  String? getReference(DateTime date) {
    final key = '${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';
    return _refs[key];
  }
}

class LectionaryCache {
  LectionaryCache._();
  static final instance = LectionaryCache._();

  final LectionaryProvider _provider = DemoLectionaryProvider();

  static const _prefKey = 'lectionary_ref_';

  Future<String?> getReferenceForDay(DateTime date) async {
    final dayKey = '${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';
    // Check SharedPreferences cache first.
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('$_prefKey$dayKey');
    if (cached != null) return cached;

    // Fall back to in-memory demo provider.
    final ref = _provider.getReference(date);
    if (ref != null) {
      await prefs.setString('$_prefKey$dayKey', ref);
    }
    return ref;
  }
}
