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
}
