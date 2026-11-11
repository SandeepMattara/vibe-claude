// Kiểm dữ liệu xăm sinh bởi crawler/tuvi_xam_build.py và bản port Dart của
// fortune-report.js / fortune-draw.js.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dem_ngay_tet/features/tuvi/xam/data/xam_models.dart';
import 'package:dem_ngay_tet/features/tuvi/xam/data/xam_repository.dart';
import 'package:dem_ngay_tet/features/tuvi/xam/logic/xam_draw.dart';
import 'package:dem_ngay_tet/features/tuvi/xam/logic/xam_report.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _read(String name) =>
    jsonDecode(File('assets/tuvi/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final meta = XamMeta.fromJson(_read('xam_meta.json'));
  final sets = {
    for (final s in XamSystem.values)
      s: (_read('xam_${s.key}.json')['sticks'] as List)
          .map((e) => XamStick.fromJson(e as Map<String, dynamic>))
          .toList(),
  };

  test('có đủ 4 chủ đề của web', () {
    expect(meta.intents.map((i) => i.key), ['general', 'work', 'bond', 'self']);
    for (final i in meta.intents) {
      expect(i.label, isNotEmpty);
      expect(i.guide, isNotEmpty);
    }
    expect(meta.intent('general').reportLabel, 'Ý nghĩa chung của quẻ');
  });

  for (final system in XamSystem.values) {
    group(system.label, () {
      final sticks = sets[system]!;

      test('đủ 100 quẻ, đánh số 1..100', () {
        expect(sticks.map((s) => s.id), List.generate(100, (i) => i + 1));
        expect(meta.index[system]!.map((e) => e.id), List.generate(100, (i) => i + 1));
      });

      test('mọi quẻ có đủ trường bắt buộc', () {
        for (final s in sticks) {
          final where = '${system.key} ${s.id}';
          expect(s.system, system, reason: where);
          for (final v in [
            s.title, s.poem, s.meaning, s.action, s.source, s.sourceScope, s.version,
            s.literaryVersion, s.translationLabel, s.columnOriginal, s.columnTranslation,
            s.translationHeading, s.revealMeaning, s.dossierVersion, s.signature,
          ]) {
            expect(v.trim(), isNotEmpty, reason: where);
          }
          expect(s.translation, isNotEmpty, reason: where);
          expect(s.translation.every((l) => l.trim().isNotEmpty), isTrue, reason: where);
          expect(s.columnOriginal, s.poem, reason: where);
          expect(fortuneSignature(s), s.signature, reason: 'chữ ký ấn bản $where');
          if (system == XamSystem.guanyin) {
            expect(['Thượng', 'Trung', 'Hạ'], contains(s.grade), reason: where);
            expect(s.traditional, isNotNull, reason: where);
            expect(s.traditional!.original.trim(), isNotEmpty, reason: where);
          } else {
            expect(s.grade, isEmpty, reason: where);
            expect(s.stems, isNotEmpty, reason: where);
            expect(s.hexagram, isNotEmpty, reason: where);
          }
          final idx = meta.index[system]![s.id - 1];
          expect(idx.title, s.title, reason: where);
          expect(idx.summary, s.revealMeaning, reason: where);
        }
      });

      test('mỗi chủ đề có đủ 8 chương theo đúng thứ tự, không đoạn rỗng', () {
        const order = ['main', 'text', 'opportunity', 'attention', 'apply', 'decision', 'step', 'review'];
        for (final s in sticks) {
          for (final intent in meta.intents) {
            final where = '${system.key} ${s.id} ${intent.key}';
            final sections = s.sectionsFor(intent.key);
            expect(sections.map((x) => x.id), order, reason: where);
            for (final sec in sections) {
              expect(sec.title.trim(), isNotEmpty, reason: where);
              expect(sec.paragraphs, isNotEmpty, reason: where);
              expect(sec.paragraphs.every((p) => p.trim().isNotEmpty), isTrue, reason: where);
            }
          }
        }
      });

      test('báo cáo TXT bản Dart trùng từng ký tự với fortuneReportText của web', () {
        for (final s in sticks) {
          for (final intent in meta.intents) {
            final text = fortuneReportText(s, intent.key, intent.reportLabel);
            final data = s.intents[intent.key]!;
            expect(text.runes.length, data.reportLength, reason: '${system.key} ${s.id} ${intent.key}');
            expect(fnv1a(text), data.reportHash, reason: '${system.key} ${s.id} ${intent.key}');
          }
        }
      });
    });
  }

  test('uniformStick luôn trong 1..100 và phủ đủ 100 số', () {
    final rng = Random(7);
    final seen = <int>{};
    for (var i = 0; i < 20000; i++) {
      final n = uniformStick(rng);
      expect(n, inInclusiveRange(1, 100));
      seen.add(n);
    }
    expect(seen.length, 100);
    expect(uniformStick(), inInclusiveRange(1, 100)); // Random.secure()
  });

  test('ngưỡng lắc điện thoại giống web (> 16)', () {
    expect(XamRitual.isShake(null, [0, 0, 9.8]), isFalse);
    expect(XamRitual.isShake([0, 0, 9.8], [0, 16, 9.8]), isFalse);
    expect(XamRitual.isShake([0, 0, 9.8], [12, 12, 9.8]), isTrue);
  });
}
