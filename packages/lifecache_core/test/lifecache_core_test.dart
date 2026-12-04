import 'dart:convert';

import 'package:lifecache_core/lifecache_core.dart';
import 'package:test/test.dart';

void main() {
  group('Synthetic generator determinism', () {
    test('same seed produces byte-identical JSON', () {
      final a = jsonEncode(generatePersona(42).toJson());
      final b = jsonEncode(generatePersona(42).toJson());
      expect(a, equals(b));
    });

    test('all generated evidence is explicitly flagged synthetic', () {
      final ds = generatePersona(11);
      expect(ds.evidence, isNotEmpty);
      expect(ds.evidence.every((e) => e.synthetic), isTrue);
      expect(ds.evidence.every((e) => e.provenance.origin.contains('SyntheticPersona')), isTrue);
    });
  });

  group('Alignment & EXIF local-naive clock skew', () {
    test('localNaive timestamps are shifted by utcOffset and uncertainty widened', () {
      const cfg = EngineConfig(utcOffset: Duration(hours: 5, minutes: 30));
      final raw = [
        Evidence(
          id: 'p1',
          type: SourceType.photo,
          tStart: DateTime.utc(2026, 12, 1, 14, 0), // 14:00 local stored as UTC
          tEnd: DateTime.utc(2026, 12, 1, 14, 0),
          source: 'photo',
          provenance: const Provenance(origin: 'MediaStore', ref: '1', clock: ClockKind.localNaive),
        ),
      ];
      final aligned = alignEvidence(raw, cfg);
      expect(aligned.items.single.tStart, DateTime.utc(2026, 12, 1, 8, 30));
      expect(aligned.items.single.tUncertainty, const Duration(minutes: 30));
      expect(aligned.notes, isNotEmpty);
    });
  });

  group('Evidence vs Inferred layer separation', () {
    test('inferred events live in separate list with capped confidence and rationale', () {
      final ds = generatePersona(42, noise: NoiseLevel.medium);
      final res = const LifeCacheEngine().run(ds.evidence);
      expect(res.events, isNotEmpty);
      expect(res.inferred, isNotEmpty);
      for (final inf in res.inferred) {
        expect(inf.confidence, lessThanOrEqualTo(0.6001));
        expect(inf.rationale, isNotEmpty);
      }
      // Graph tags inferred nodes strictly as Layer.inferred
      final infNodes = res.graph.nodes.where((n) => n.kind == NodeKind.inferred);
      expect(infNodes.every((n) => n.layer == Layer.inferred), isTrue);
      final evNodes = res.graph.nodes.where((n) => n.kind == NodeKind.event);
      expect(evNodes.every((n) => n.layer == Layer.evidence), isTrue);
    });
  });

  group('Contradictions & user override', () {
    test('detects all 3 conflict kinds on seed 42 and respects override', () {
      final ds = generatePersona(42, noise: NoiseLevel.medium);
      final res = const LifeCacheEngine().run(ds.evidence);
      final kinds = res.conflicts.map((c) => c.kind).toSet();
      expect(kinds, containsAll([ConflictKind.cancelled, ConflictKind.timeShift, ConflictKind.impossibleLocation]));

      // Override the cancelled conflict -> confidence jumps to 0.95 and cancelled becomes false
      final cancelledConflict = res.conflicts.firstWhere((c) => c.kind == ConflictKind.cancelled);
      final resOverride = const LifeCacheEngine().run(ds.evidence, overrides: {cancelledConflict.id});
      final updated = resOverride.conflicts.firstWhere((c) => c.id == cancelledConflict.id);
      expect(updated.userOverride, isNotNull);
      final ev = resOverride.eventContaining(cancelledConflict.evidenceIds.first)!;
      expect(ev.cancelled, isFalse);
      expect(ev.confidence, closeTo(0.95, 0.001));
    });
  });

  group('Rule-based Ask query', () {
    test('answers "what happened at my college presentation?" on seed 42', () {
      final ds = generatePersona(42, noise: NoiseLevel.medium);
      final res = const LifeCacheEngine().run(ds.evidence);
      final ans = answerQuery(res, 'what happened at my college presentation?');
      expect(ans.focus, isNotNull);
      expect(ans.focus!.title.toLowerCase(), contains('presentation'));
      expect(ans.items, isNotEmpty);
    });
  });

  group('Benchmark beats naive baseline', () {
    test('LifeCache outperforms baseline on ARI and inference recall', () {
      final ds = generatePersona(11, noise: NoiseLevel.medium);
      final ours = evaluateEngine(ds);
      final base = evaluateBaseline(ds);
      expect(ours.clusteringAri, greaterThan(base.clusteringAri));
      expect(ours.contradictionRecall, greaterThan(base.contradictionRecall));
    });
  });

  group('Edge cases & robustness', () {
    test('empty input produces empty result and safe query answer', () {
      final res = const LifeCacheEngine().run(const []);
      expect(res.events, isEmpty);
      expect(res.inferred, isEmpty);
      expect(res.conflicts, isEmpty);
      final ans = answerQuery(res, 'anything');
      expect(ans.focus, isNull);
      expect(ans.items, isEmpty);
    });

    test('tEnd before tStart is clamped with an alignment note', () {
      final t = DateTime.utc(2026, 12, 1, 10, 0);
      final raw = [
        Evidence(
          id: 'bad-dur',
          type: SourceType.document,
          tStart: t,
          tEnd: t.subtract(const Duration(minutes: 10)),
          source: 'doc',
          provenance: const Provenance(origin: 'Test', ref: '1'),
        ),
      ];
      final aligned = alignEvidence(raw, const EngineConfig());
      expect(aligned.items.single.tEnd, equals(t));
      expect(aligned.notes.single.note, contains('clamped'));
    });

    test('single GPS outlier inside a stay does not split the stay and triggers impossibleLocation', () {
      final base = DateTime.utc(2026, 12, 1, 6, 0);
      const mainLoc = GeoPoint(18.5310, 73.8446);
      const glitchLoc = GeoPoint(19.0760, 72.8777); // ~120 km away
      final raw = [
        Evidence(id: 'l1', type: SourceType.location, tStart: base, tEnd: base, geo: mainLoc, speedMps: 0.1, placeName: 'Main Building', source: 'loc', provenance: const Provenance(origin: 'Test', ref: '1')),
        Evidence(id: 'p1', type: SourceType.photo, tStart: base.add(const Duration(minutes: 5)), tEnd: base.add(const Duration(minutes: 5)), geo: glitchLoc, text: 'IMG_1.jpg', source: 'photo', provenance: const Provenance(origin: 'Test', ref: '2')),
        Evidence(id: 'l2', type: SourceType.location, tStart: base.add(const Duration(minutes: 10)), tEnd: base.add(const Duration(minutes: 10)), geo: mainLoc, speedMps: 0.1, placeName: 'Main Building', source: 'loc', provenance: const Provenance(origin: 'Test', ref: '3')),
      ];
      final res = const LifeCacheEngine().run(raw);
      expect(res.events.length, equals(1));
      expect(res.conflicts.any((c) => c.kind == ConflictKind.impossibleLocation), isTrue);
    });

    test('routine gap inference triggers on missing recurring lunch day', () {
      final raw = <Evidence>[];
      for (final day in [0, 1, 3]) {
        final t = DateTime.utc(2026, 12, 1 + day, 7, 30); // 13:00 IST
        raw.add(Evidence(id: 'lunch-$day', type: SourceType.location, tStart: t, tEnd: t.add(const Duration(minutes: 40)), geo: Places.canteen.geo, speedMps: 0.1, placeName: 'Canteen', source: 'loc', provenance: Provenance(origin: 'Test', ref: 'l$day')));
      }
      // Day 2 has only a morning event, leaving 13:00 IST empty
      final d2Morning = DateTime.utc(2026, 12, 3, 3, 30);
      raw.add(Evidence(id: 'd2-morn', type: SourceType.location, tStart: d2Morning, tEnd: d2Morning.add(const Duration(minutes: 60)), geo: Places.main.geo, speedMps: 0.1, placeName: 'Main Building', source: 'loc', provenance: const Provenance(origin: 'Test', ref: 'm2')));

      final res = const LifeCacheEngine().run(raw);
      final routine = res.inferred.where((i) => i.kind == InferenceKind.routine).toList();
      expect(routine, isNotEmpty);
      expect(routine.first.title, contains('Canteen'));
      expect(routine.first.confidence, lessThanOrEqualTo(0.6));
    });

    test('timeShift override splits calendar plan into separate plannedOnly event', () {
      final ds = generatePersona(42, noise: NoiseLevel.medium);
      final base = const LifeCacheEngine().run(ds.evidence);
      final ts = base.conflicts.firstWhere((c) => c.kind == ConflictKind.timeShift);
      final overridden = const LifeCacheEngine().run(ds.evidence, overrides: {ts.id});
      expect(overridden.events.length, equals(base.events.length + 1));
      expect(overridden.conflicts.firstWhere((c) => c.id == ts.id).userOverride, isNotNull);
    });

    test('Evidence JSON round-trip preserves all fields', () {
      final ds = generatePersona(7);
      final orig = ds.evidence.firstWhere((e) => e.geo != null);
      final decoded = Evidence.fromJson(orig.toJson());
      expect(decoded.id, equals(orig.id));
      expect(decoded.type, equals(orig.type));
      expect(decoded.tStart, equals(orig.tStart));
      expect(decoded.geo!.lat, closeTo(orig.geo!.lat, 1e-9));
      expect(decoded.synthetic, equals(orig.synthetic));
      expect(decoded.provenance.origin, equals(orig.provenance.origin));
    });
  });
}
