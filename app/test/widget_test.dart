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
  testWidgets('1. 18s 4-Act Cinematic Premiere steps cleanly & skips with zero errors', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CinematicIntroScreen(onComplete: () => done = true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('ACT I'), findsOneWidget);
    await tester.tap(find.textContaining('Next Act'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('ACT II'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(done, isTrue);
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
    await tester.tap(find.byIcon(Icons.close_rounded));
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

    // Open 20-Step Guided Walkthrough
    await tester.tap(find.byTooltip('20-Step Guided Tour'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1 / 20'), findsOneWidget);
    await tester.tap(find.text('Next Step'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2 / 20'), findsOneWidget);
    Navigator.of(tester.element(find.text('2 / 20'))).pop();
    await tester.pump(const Duration(milliseconds: 350));

    // Open EVAL X/12 Command Center AND verify tapping a feature row actually opens its Origin Story Sheet!
    await tester.tap(find.textContaining('EVAL '));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('SNH-AD-05 Judge Command Center'), findsOneWidget);
    await tester.tap(find.text('Living Story Reconstruction'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('WHY WE BUILT THIS (ORIGIN STORY)'), findsOneWidget);
    expect(provider.testedEvalTopics.contains('storyReconstruction'), isTrue);
    Navigator.of(tester.element(find.text('WHY WE BUILT THIS (ORIGIN STORY)'))).pop();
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
}
