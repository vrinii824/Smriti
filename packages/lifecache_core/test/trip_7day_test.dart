import 'package:lifecache_core/lifecache_core.dart';
import 'package:test/test.dart';

void main() {
  group('7-Day Goa & Hampi Trip Incremental Simulation (Day 1 -> Day 7)', () {
    const engine = LifeCacheEngine();

    test('Day 1: fixes EXIF clock skew, detects Flight timeShift, infers Airport->Resort travel', () {
      final res = engine.run(generateTripUpToDay(1));
      expect(res.alignmentNotes, isNotEmpty);
      expect(res.conflicts.any((c) => c.kind == ConflictKind.timeShift), isTrue);
      expect(res.inferred.any((i) => i.kind == InferenceKind.travel && i.title.contains('Baga Beach Resort')), isTrue);
    });

    test('Day 2: detects Scuba Diving cancellation and answers "Was scuba diving cancelled?"', () {
      final res = engine.run(generateTripUpToDay(2));
      expect(res.conflicts.any((c) => c.kind == ConflictKind.cancelled), isTrue);
      final scuba = res.events.firstWhere((e) => e.title.contains('Scuba'));
      expect(scuba.cancelled, isTrue);
      final ans = answerQuery(res, 'Was scuba diving cancelled?');
      expect(ans.focus, isNotNull);
      expect(ans.focus!.title, contains('Scuba'));
    });

    test('Day 3: rejects Delhi GPS glitch without splitting Old Goa stay and flags impossibleLocation', () {
      final res = engine.run(generateTripUpToDay(3));
      expect(res.conflicts.any((c) => c.kind == ConflictKind.impossibleLocation), isTrue);
      final oldGoaEvents = res.events.where((e) => e.placeName == 'Basilica of Bom Jesus').toList();
      expect(oldGoaEvents.length, equals(1));
      expect(res.inferred.any((i) => i.title.contains('Panjim')), isTrue);
    });

    test('Day 4: corroborates Dudhsagar Falls across 5 signals (>98% confidence)', () {
      final res = engine.run(generateTripUpToDay(4));
      final falls = res.events.firstWhere((e) => e.placeName == 'Dudhsagar Falls');
      expect(falls.confidence, greaterThan(0.98));
      expect(falls.reasons.length, greaterThanOrEqualTo(4));
    });

    test('Day 5: detects Goa->Hampi highway trip and answers "Where was the best sunset?"', () {
      final res = engine.run(generateTripUpToDay(5));
      expect(res.events.any((e) => e.kind == EventKind.trip), isTrue);
      final ans = answerQuery(res, 'Where was the best sunset?');
      expect(ans.focus, isNotNull);
      expect(ans.focus!.placeName, equals('Matanga Hill'));
    });

    test('Day 6: detects Coracle timeShift, supports live manual note + persistent user override', () {
      final raw = [
        ...generateTripUpToDay(6),
        Evidence(
          id: 'usr-live-note-d6',
          type: SourceType.voiceNote,
          tStart: DateTime.utc(2026, 12, 6, 13, 0),
          tEnd: DateTime.utc(2026, 12, 6, 13, 2),
          placeName: 'Hampi Bazaar',
          text: 'Bought stone souvenir at Hampi Bazaar',
          source: 'user_note',
          provenance: const Provenance(origin: 'UserCapture', ref: 'usr-live-note-d6'),
          synthetic: false,
        ),
      ];
      final res = engine.run(raw);
      expect(res.conflicts.where((c) => c.kind == ConflictKind.timeShift).length, greaterThanOrEqualTo(2));
      final ansChariot = answerQuery(res, 'Where did I see the stone chariot?');
      expect(ansChariot.focus?.placeName, equals('Vittala Temple'));
      final ansSouvenir = answerQuery(res, 'Where did I buy a souvenir?');
      expect(ansSouvenir.focus?.placeName, equals('Hampi Bazaar'));

      // User overrides the Scuba cancellation -> flips cancelled to false & confidence to 0.95
      final scubaConflict = res.conflicts.firstWhere((c) => c.kind == ConflictKind.cancelled);
      final overridden = engine.run(raw, overrides: {scubaConflict.id});
      expect(overridden.eventContaining(scubaConflict.evidenceIds.first)!.cancelled, isFalse);
      expect(overridden.eventContaining(scubaConflict.evidenceIds.first)!.confidence, closeTo(0.95, 0.001));
    });

    test('Day 7: full 7-day trip completes cleanly with return Hubli travel inference & <50ms runtime', () {
      final sw = Stopwatch()..start();
      final res = engine.run(generateTripUpToDay(7));
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(50));
      expect(res.inferred.any((i) => i.title.contains('Hubli Airport')), isTrue);
      // Every single layer remains strictly separated
      for (final inf in res.inferred) {
        expect(inf.confidence, lessThanOrEqualTo(0.6001));
        expect(inf.rationale, isNotEmpty);
      }
      final ansHome = answerQuery(res, 'Where was my return flight?');
      expect(ansHome.focus?.placeName, equals('Hubli Airport'));
    });
  });
}
