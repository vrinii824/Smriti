import 'package:lifecache_core/lifecache_core.dart';
import 'package:test/test.dart';

void main() {
  group('SNH-AD-05 Presentation Story', () {
    test('covers all 8 modalities, inferred travel gap, and all 3 conflict kinds', () {
      final raw = generatePresentationStory();
      final modalities = raw.map((e) => e.type).toSet();
      expect(modalities, containsAll(SourceType.values));

      final res = const LifeCacheEngine().run(raw);
      expect(res.events, isNotEmpty);
      expect(res.inferred, isNotEmpty);
      expect(res.inferred.every((i) => i.confidence <= 0.6001), isTrue);

      final conflictKinds = res.conflicts.map((c) => c.kind).toSet();
      expect(
        conflictKinds,
        containsAll([
          ConflictKind.cancelled,
          ConflictKind.timeShift,
          ConflictKind.impossibleLocation,
        ]),
      );

      final ans = answerQuery(res, 'What happened during my college presentation last Thursday?');
      expect(ans.focus, isNotNull);
      expect(ans.focus!.title.toLowerCase(), contains('presentation'));
      expect(ans.items.any((i) => i.layer == Layer.evidence), isTrue);
      expect(ans.items.any((i) => i.layer == Layer.inferred), isTrue);

      // Zero raw coordinates leaked in conflict descriptions & correct GPS glitch culprit
      final gpsConf = res.conflicts.firstWhere((c) => c.kind == ConflictKind.impossibleLocation);
      expect(gpsConf.description, isNot(contains('18.5')));
      expect(gpsConf.description, isNot(contains('Location of location')));
      expect(gpsConf.evidenceIds.first, equals('pres-1856-glitch-photo'));

      // Broad summary query returns rich chronological items (both verified & estimated!)
      final sumAns = answerQuery(res, 'Summarize my day');
      expect(sumAns.items.length, greaterThanOrEqualTo(5));
      expect(sumAns.items.any((i) => i.layer == Layer.inferred), isTrue);
    });

    test('supports Hinglish query resolution', () {
      final res = const LifeCacheEngine().run(generatePresentationStory());
      final ans = answerQuery(res, 'gym cancel hua kya?');
      expect(ans.focus, isNotNull);
      expect(ans.focus!.cancelled, isTrue);
    });

    test('synthesizes human titles for real captures without calendar entries', () {
      final now = DateTime.utc(2026, 12, 6, 4, 30); // 10:00 IST
      final res = const LifeCacheEngine().run([
        Evidence(
          id: 'u1',
          type: SourceType.voiceNote,
          tStart: now,
          tEnd: now,
          text: 'Ideas for the investor pitch',
          source: 'voice',
          provenance: const Provenance(origin: 'VoiceRecorder', ref: 'v1'),
          mediaPath: '/tmp/v1.m4a',
        ),
      ]);
      expect(res.events.single.title, equals('Ideas for the investor pitch'));
      expect(res.events.single.evidence.single.mediaPath, equals('/tmp/v1.m4a'));
    });
  });
}
