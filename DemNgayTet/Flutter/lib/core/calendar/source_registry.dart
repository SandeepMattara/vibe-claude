import 'package:flutter/foundation.dart';

import 'event_source.dart';
import 'sources/buddhist_source.dart';
import 'sources/catholic_source.dart';
import 'sources/family_source.dart';
import 'sources/work_source.dart';

class SourceRegistry extends ChangeNotifier {
  SourceRegistry._();
  static final instance = SourceRegistry._();

  final sources = <CalendarEventSource>[
    const WorkSource(),
    const FamilySource(),
    const CatholicSource(),
    const BuddhistSource(),
  ];

  int _activeIndex = 0;

  int get activeIndex => _activeIndex;
  CalendarEventSource get active => sources[_activeIndex];

  void setActive(int index) {
    if (index < 0 || index >= sources.length) return;
    if (index == _activeIndex) return;
    _activeIndex = index;
    notifyListeners();
  }

  void next() => setActive((_activeIndex + 1) % sources.length);
  void prev() => setActive((_activeIndex - 1 + sources.length) % sources.length);
}
