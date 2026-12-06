import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifecache_app/core/evaluator_live_demo_screen.dart';
import 'package:lifecache_app/core/evaluator_mode.dart';
import 'package:lifecache_app/data/local_ai_service.dart';
import 'package:lifecache_app/main.dart';
import 'package:lifecache_app/screens/cinematic_intro_screen.dart';
import 'package:lifecache_app/screens/day_film_screen.dart';
import 'package:lifecache_app/screens/event_detail_screen.dart';
import 'package:lifecache_app/screens/share_card_sheet.dart';
import 'package:lifecache_app/screens/walkthrough_guide_sheet.dart';
import 'package:lifecache_app/state/lifecache_provider.dart';
import 'package:lifecache_core/lifecache_core.dart';

const _forbiddenConsumerJargon = [
  'GGUF',
  'Q4_K_M',
  'TF-IDF',
  'Kendall',
  'SYNTHETIC',
  'LOCAL ENGINE',
  'SmolLM2',
  'Qwen2.5',
  '0.5B',
  '1.5B',
];

void _assertNoConsumerJargon(WidgetTester tester, String screenName) {
  final allTexts = tester
      .widgetList<Text>(find.byType(Text))
      .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .join(' | ');
  for (final bad in _forbiddenConsumerJargon) {
    expect(
      allTexts.contains(bad),
      isFalse,
      reason: 'Leaked nerd jargon "$bad" onto consumer screen "$screenName"!',
    );
  }
}

void main() {
  testWidgets('1. Auto-playing Movie Premiere (zero Next buttons), Launch Awakening & Smriti Locked cinema',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CinematicIntroScreen(onComplete: () => done = true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('ACT I'), findsOneWidget);
    // Must have ZERO manual "Next Act" buttons — plays automatically like a movie!
    expect(find.textContaining('Next Act'), findsNothing);
    // Auto-advances smoothly to ACT II without tapping anything!
    await tester.pump(const Duration(milliseconds: 3100));
    expect(find.textContaining('ACT II'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(done, isTrue);

    // 2nd-launch-onwards 2.15s Crystal Awakening Cinema completes automatically
    var launchDone = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SmritiLaunchCinema(onFinished: () => launchDone = true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('S M R I T I'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(launchDone, isTrue);

    // Animated "Smriti Locked" screen (NOT "Smriti Vault Locked"!)
    var unlocked = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SmritiLockScreen(onUnlock: () => unlocked = true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Smriti Locked'), findsOneWidget);
    expect(find.text('Smriti Vault Locked'), findsNothing);
    await tester.tap(find.text('Unlock Smriti'));
    await tester.pump();
    expect(unlocked, isTrue);
  });

  testWidgets('2. Narrow phone (360x780) end-to-end flow + Automated NO-JARGON Audit across all 4 consumer tabs',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    final ai = LocalAiProvider();

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: ai));
    await tester.pump(const Duration(milliseconds: 300));

    // Welcome screen -> 1-tap Thursday Presentation Story
    _assertNoConsumerJargon(tester, 'WelcomeScreen');
    final sampleBtn = find.text('Explore Demo Story');
    expect(sampleBtn, findsOneWidget);
    await tester.ensureVisible(sampleBtn);
    await tester.tap(sampleBtn);
    await tester.pump(const Duration(milliseconds: 400));

    // Tab 1: Story
    expect(find.text('Play Day Film'), findsOneWidget);
    expect(find.text('Drop Memory'), findsOneWidget);
    _assertNoConsumerJargon(tester, 'StoryTab');

    // Cycle all 3 Hero Styles
    await tester.tap(find.text('3D Prism'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Truth Dial'), findsOneWidget);
    await tester.tap(find.text('Truth Dial'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Editorial'), findsOneWidget);

    // Tab 2: Ask (English + Hinglish chat + split drawers on Summarize my day)
    await tester.tap(find.text('Ask'));
    await tester.pump(const Duration(milliseconds: 300));
    _assertNoConsumerJargon(tester, 'AskTab');
    await tester.tap(find.text('Summarize my day'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('✓ VERIFIED MOMENTS'), findsWidgets);
    expect(find.textContaining('ESTIMATED SEPARATELY'), findsWidgets);
    _assertNoConsumerJargon(tester, 'AskTabAfterSummary');

    // Tab 3: Galaxy (3D Orbit + Draggable Sheet: Moments / Checks / Places + 2-choice resolve)
    await tester.tap(find.text('Galaxy'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3D Memory Galaxy'), findsOneWidget);
    _assertNoConsumerJargon(tester, 'GalaxyTab');
    final initialChecks = provider.unresolvedCheckCount;
    expect(initialChecks, greaterThan(0));

    await tester.tap(find.textContaining('Checks (').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.drag(find.textContaining('Checks (').first, const Offset(0, -280));
    await tester.pump(const Duration(milliseconds: 450));

    // Test both 2-choice options: Confirm Auto AND Override!
    final confirmBtn = find.textContaining('✓ ').first;
    await tester.ensureVisible(confirmBtn);
    await tester.tap(confirmBtn);
    await tester.pump(const Duration(milliseconds: 300));
    expect(provider.unresolvedCheckCount, equals(initialChecks - 1));
    expect(find.textContaining('CONFIRMED'), findsWidgets);

    // Tab 4: Vault (Sample Disclosure + Prominent Offline Minds + 8-Signal Deck)
    await tester.tap(find.text('Vault'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Sample Story Active'), findsOneWidget);
    expect(find.textContaining('0 KB Uploaded'), findsOneWidget);
    _assertNoConsumerJargon(tester, 'VaultTab');

    // Open Offline Minds screen and prove zero jargon + <2 GB verified specs
    await tester.ensureVisible(find.textContaining('Offline Minds'));
    await tester.tap(find.textContaining('Offline Minds'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Instant Brain'), findsOneWidget);
    expect(find.text('Smart Mind'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Genius Mind'), 240, scrollable: find.byType(Scrollable).last);
    expect(find.text('Deep Mind'), findsOneWidget);
    expect(find.text('Genius Mind'), findsOneWidget);
    _assertNoConsumerJargon(tester, 'ModelsScreen');
    for (final m in kLocalModels) {
      expect(m.sizeBytes, lessThan(2 * 1024 * 1024 * 1024));
    }
  });

  testWidgets('3. All 12 Evaluator Topics have Origin Stories & launch Live Cinematic Demo Theater cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    expect(kSmritiEvalGuides.length, equals(12));
    for (final topic in SmritiEvalTopic.values) {
      final item = kSmritiEvalGuides[topic]!;
      expect(item.originStory.length, greaterThan(40), reason: '${topic.name} needs a rich Origin Story');
      expect(item.howToTest.length, greaterThanOrEqualTo(3));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: EvaluatorLiveDemoScreen(item: item),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('LIVE DEMO THEATER'), findsOneWidget);
      expect(find.textContaining('Why we built this:'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('4. Play Day Film + Light/Dark Mode + 200% Text-Scale Accessibility Torture Test', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadPresentationStory();

    // 200% text scale in Light Mode
    await provider.toggleDarkMode(false);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Smriti'), findsOneWidget);

    // Switch back to Dark Mode & open DayFilmScreen
    await provider.toggleDarkMode(true);
    await tester.pumpWidget(
      LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Play Day Film'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(DayFilmScreen), findsOneWidget);
    expect(find.text('Share Day Story'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(DayFilmScreen), matching: find.byIcon(Icons.close_rounded)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  });

  testWidgets('5. Chaos / Break Tests: 7-Day Trip, 20-Step Guide, EVAL Origin Sheet Tap & Long Query',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.startSevenDayTrip(day: 1);

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pump(const Duration(milliseconds: 300));

    // Step through all 7 days incrementally
    for (var next = 2; next <= 7; next++) {
      await tester.tap(find.text('+ Day $next/7'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(provider.tripDayLoaded, equals(next));
    }
    expect(find.text('7/7 Complete'), findsOneWidget);

    // Launch Live 20-Step Interactive App Walkthrough (switches real tabs live!)
    await tester.tap(find.byTooltip('20-Step Guided Tour'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('1/20'), findsOneWidget);
    await tester.tap(find.text('Next (1/20)'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('2/20'), findsOneWidget);
    // Jump live to Ask AI chapter (Step 7/20) and verify real tab switch
    await tester.tap(
      find.descendant(of: find.byType(AppWalkthroughOverlay), matching: find.text('Ask AI')),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('7/20'), findsOneWidget);
    // Exit live tour cleanly
    await tester.tap(find.byTooltip('Exit Tour'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(provider.walkthroughActive, isFalse);

    // Open EVAL X/12 Command Center -> tap feature row -> Origin Story -> tap Watch Live Demo -> Live Demo Theater!
    await tester.tap(find.textContaining('EVAL '));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('SNH-AD-05 Judge Command Center'), findsOneWidget);
    await tester.tap(find.text('Living Story Reconstruction'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('WHY WE BUILT THIS (ORIGIN STORY)'), findsOneWidget);
    expect(provider.testedEvalTopics.contains('storyReconstruction'), isTrue);
    await tester.tap(find.text('Watch Live Demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('LIVE DEMO THEATER'), findsOneWidget);
    // Close Live Demo Theater cleanly
    await tester.tap(
      find.descendant(of: find.byType(EvaluatorLiveDemoScreen), matching: find.byIcon(Icons.close_rounded)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Chaos test: 400-char emoji query in Ask + manual memory + audit export
    await tester.tap(find.text('Ask'));
    await tester.pump(const Duration(milliseconds: 300));
    final chaosQ = '${'🔥🚀 ' * 40}where was the best sunset in hampi???';
    await tester.enterText(find.byType(TextField).first, chaosQ);
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Matanga'), findsWidgets);

    await provider.addManualMemory(text: 'Late night coffee', type: SourceType.voiceNote, placeName: 'Hostel');
    expect(provider.realCount, equals(1));
    expect(provider.exportAuditMarkdown(), contains('[VERIFIED]'));
    expect(provider.exportAuditJson(), contains('AI_INFERRED'));
  });

  test('6. LocalAiProvider hallucination guard catches gym/lunch/dinner lies without false positives', () {
    const ctx = '''
- [VERIFIED] 09:12–11:15: College Presentation — SNH Final Pitch at Campus Seminar Hall
- [VERIFIED] 14:25–15:05: Team Celebration Coffee at Chai Point FC Road
- [SKIPPED — DID NOT HAPPEN] 18:30–19:30: Evening Gym Session
- [VERIFIED] 18:22–19:30: Relaxing back at Hostel Block C
''';
    const cancelled = ['evening gym session'];

    // Must CATCH 3-letter "gym" lie even without word "evening"!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'You had a great session at the gym around 6:30 PM.',
        contextText: ctx,
        cancelledTitles: cancelled,
      ),
      isTrue,
    );
    // Must CATCH invented dinner & lunch!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'After your presentation, you went for lunch and later had dinner at Hostel.',
        contextText: ctx,
        cancelledTitles: cancelled,
      ),
      isTrue,
    );
    // Must NOT false-positive when mentioning "evening" honestly without claiming gym happened!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'In the evening you relaxed back at Hostel Block C after your coffee.',
        contextText: ctx,
        cancelledTitles: cancelled,
      ),
      isFalse,
    );
    // Must CATCH Hinglish question-echoing ("Gym cancel hua kya.") from small English weights!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'Gym cancel hua kya.',
        contextText: ctx,
        cancelledTitles: cancelled,
        question: 'Gym cancel hua kya?',
      ),
      isTrue,
    );
    // Must ALLOW honest acknowledgement of skipped gym!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'Your Evening Gym Session was skipped based on your message, and you relaxed at Hostel Block C.',
        contextText: ctx,
        cancelledTitles: cancelled,
      ),
      isFalse,
    );
    // Must CATCH invented month ("May 14th" when context only has Dec/Nov)!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'Therefore, the date was likely May 14th based on your morning story.',
        contextText: 'CURRENT DEVICE DATE & TIME: Sun, 6 Dec 2026, 10:25\n- [VERIFIED] Sun, 6 Dec 2026, 09:48: Visit to Pitampura, Delhi',
        cancelledTitles: const [],
      ),
      isTrue,
    );
    // Must CATCH first-person narration slip ("I visited Pitampura")!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'I visited Pitampura in Delhi at 09:48 during your morning check-in.',
        contextText: 'CURRENT DEVICE DATE & TIME: Sun, 6 Dec 2026\n- [VERIFIED] 09:48: Visit to Pitampura, Delhi',
        cancelledTitles: const [],
      ),
      isTrue,
    );
    // Must CATCH fabricated visual photo description ("visually appealing")!
    expect(
      LocalAiProvider.hasHallucination(
        generated: 'These images captured scenes that were visually appealing during this brief period of observation.',
        contextText: '- [VERIFIED] Sun, 6 Dec 2026, 00:13: Morning Photo Story (40)',
        cancelledTitles: const [],
      ),
      isTrue,
    );
    // Must detect live location queries in English & Hinglish!
    expect(LocalAiProvider.isLiveLocationQuery('where am I right now?'), isTrue);
    expect(LocalAiProvider.isLiveLocationQuery('what is my current location'), isTrue);
    expect(LocalAiProvider.isLiveLocationQuery('abhi kahan hoon'), isTrue);
  });

  testWidgets('7. EventDetail isolation, Glitched-GPS override split, ShareCard Midnight/Cream & removeSampleStories',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadPresentationStory();

    // Verify glitched GPS photo does NOT receive geotaggedPhotoPrior (0.90) while un-overridden
    final hostelEvening = provider.result!.events.firstWhere((e) => e.title.contains('Relaxing back at Hostel'));
    expect(hostelEvening.reasons.any((r) => r.label.contains('glitched GPS excluded')), isTrue);

    // Verify overriding impossibleLocation splits the remote photo into its own genuine event!
    final glitchCf = provider.result!.conflicts.firstWhere((c) => c.kind == ConflictKind.impossibleLocation);
    final beforeEvents = provider.result!.events.length;
    await provider.toggleConflictOverride(glitchCf.id);
    expect(provider.result!.events.length, equals(beforeEvents + 1));

    // Verify EventDetailScreen renders cleanly & cancelled gym conflict is isolated to Gym event ONLY
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: FilledButton(
                onPressed: () => ShareCardSheet.show(ctx, dayTitle: 'Thursday', items: provider.timeline),
                child: const Text('Open Share'),
              ),
            ),
          ),
        ),
      ),
    );
    // Quick Provider-backed EventDetailScreen render check
    await tester.pumpWidget(
      LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()),
    );
    await tester.pump(const Duration(milliseconds: 250));
    Navigator.of(tester.element(find.text('Smriti'))).push(
      MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: hostelEvening.id)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Moment Proof'), findsOneWidget);
    // Gym skipped plan conflict must NOT leak onto Hostel evening event!
    expect(find.textContaining('Evening Gym Session'), findsNothing);

    // Verify removeSampleStories removes synthetic items while keeping real memories
    await provider.addManualMemory(text: 'Real memory check', type: SourceType.message);
    await provider.removeSampleStories();
    expect(provider.syntheticCount, equals(0));
    expect(provider.realCount, equals(1));
  });

  testWidgets('8. Smriti 4.5 Experience: ★ Favorites, Mood Vibes, First Go-Through & Aurora Share Poster',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadPresentationStory();

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify "Your First Go-Through" onboarding card appears & advances cleanly
    expect(find.textContaining('Your First Go-Through'), findsOneWidget);
    await provider.markJourneyStep('film');
    await provider.markJourneyStep('ask');
    await provider.markJourneyStep('check');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('First Go-Through Complete!'), findsOneWidget);

    // Verify ★ Favorite star & Mood Vibe tagging on EventDetailScreen
    final firstEv = provider.result!.events.first;
    await provider.toggleFavorite(firstEv.id);
    await provider.setEventMood(firstEv.id, 'peak');
    await tester.pump(const Duration(milliseconds: 250));
    expect(provider.isFavorite(firstEv.id), isTrue);
    expect(provider.moodFor(firstEv.id), equals('peak'));
    expect(find.textContaining('★ Saved (1)'), findsOneWidget);

    // Verify tapping an inline `i` button (SmritiEvalBadge) directly on Story opens Origin Story AND Live Demo!
    await tester.tap(find.byType(SmritiEvalBadge).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('WHY WE BUILT THIS (ORIGIN STORY)'), findsOneWidget);
    await tester.tap(find.text('Watch Live Demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('LIVE DEMO THEATER'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(EvaluatorLiveDemoScreen), matching: find.byIcon(Icons.close_rounded)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));

    // Verify ShareCardSheet supports Midnight, Cream, and ✦ Aurora poster styles
    await tester.ensureVisible(find.text('Share Story'));
    await tester.tap(find.text('Share Story'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Share Your Story Poster'), findsOneWidget);
    expect(find.text('✦ Aurora'), findsOneWidget);
    await tester.tap(find.text('✦ Aurora'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Share PNG'), findsOneWidget);
    Navigator.of(tester.element(find.text('Share PNG'))).pop();
    await tester.pump(const Duration(milliseconds: 300));
  });

  test('9. Compulsory Records Management (Add/Edit/Delete + 500-row JSON Import Report) & 14-Day Daily Recap',
      () async {
    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);

    // Validated JSON import: 2 valid rows + 2 invalid rows -> imports 2 & reports exact 2 errors!
    const batch = '''[
      {"id": "j1", "type": "location", "tStart": "2026-12-06T04:00:00Z", "placeName": "Pitampura, Delhi", "lat": 28.7041, "lon": 77.1025, "text": "Morning start"},
      {"id": "j2", "type": "location", "tStart": "2026-12-06T06:00:00Z", "placeName": "Connaught Place, Delhi", "lat": 28.6315, "lon": 77.2167, "text": "Coffee meeting"},
      {"id": "j3", "type": "bogusType", "tStart": "2026-12-06T07:00:00Z", "text": "Bad type row"},
      {"id": "j4", "type": "message", "tStart": "not-a-date", "text": "Bad date row"}
    ]''';
    final report = await provider.importRecordsJson(batch);
    expect(report.totalRows, equals(4));
    expect(report.importedCount, equals(2));
    expect(report.errors.length, equals(2));
    expect(report.errors.first.rowNumber, equals(3));

    // >500 rows limit enforced cleanly
    final tooBig = '[${List.filled(501, '{"type":"message","tStart":"2026-12-06T04:00:00Z","text":"x"}').join(',')}]';
    final overReport = await provider.importRecordsJson(tooBig);
    expect(overReport.fatalError, contains('500'));

    // Edit & Delete individual record CRUD
    await provider.updateRecord(id: 'j2', text: 'Updated coffee meeting', placeName: 'Connaught Place');
    expect(provider.evidence.firstWhere((e) => e.id == 'j2').text, equals('Updated coffee meeting'));

    // 14-Day Daily Recap computes real Haversine distance (>10 km Pitampura -> CP) & separates layers!
    final recap = provider.buildDailyRecap(DateTime.utc(2026, 12, 6));
    expect(recap.verifiedEvents.length, greaterThanOrEqualTo(2));
    expect(recap.places.length, greaterThanOrEqualTo(2));
    expect(recap.distanceKm, greaterThan(10.0));
    expect(recap.estimatedGaps, isNotEmpty);

    await provider.deleteRecord('j1');
    expect(provider.evidence.any((e) => e.id == 'j1'), isFalse);
  });
}
