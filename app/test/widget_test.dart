import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifecache_app/data/local_ai_service.dart';
import 'package:lifecache_app/main.dart';
import 'package:lifecache_app/screens/cinematic_intro_screen.dart';
import 'package:lifecache_app/state/lifecache_provider.dart';
import 'package:lifecache_core/lifecache_core.dart';

void main() {
  testWidgets('CinematicIntroScreen renders cleanly without layout or paint errors', (tester) async {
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
    await tester.pump(const Duration(milliseconds: 2200));
    expect(find.text('LifeCache'), findsOneWidget);
    expect(find.text('Start 20-Step Interactive Tour'), findsOneWidget);
    await tester.tap(find.text('Skip →'));
    await tester.pump();
    expect(done, isTrue);
  });

  testWidgets('Narrow phone (360x780): Onboarding, 3D TimeTunnel, Ask, Conflicts, Graph, Insights, Local AI', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    final ai = LocalAiProvider();

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: ai));
    await tester.pump(const Duration(milliseconds: 300));

    // 1. First-run screen -> one-tap demo persona
    final loadBtn = find.text('Load Demo Persona (Instant)');
    expect(loadBtn, findsOneWidget);
    await tester.ensureVisible(loadBtn);
    await tester.tap(loadBtn);
    await tester.pump(const Duration(milliseconds: 400));

    // 2. Timeline renders SYNTHETIC + DIRECT EVIDENCE in 3D TimeTunnel
    expect(find.text('SYNTHETIC'), findsOneWidget);
    expect(find.text('DIRECT EVIDENCE'), findsWidgets);

    // 3. Switch to Ask tab and run default query
    await tester.tap(find.text('Ask'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('presentation'), findsWidgets);

    // 4. Switch to Conflicts tab (FracturedCards)
    await tester.tap(find.text('Conflicts').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Resolution Trust Hierarchy'), findsOneWidget);

    // 5. Switch to 3D OrbitGraph tab
    await tester.tap(find.text('Graph'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3D Memory Helix Graph'), findsOneWidget);

    // 6. Open Life Insights screen
    await tester.tap(find.byTooltip('Life Insights'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Evidence Health'), findsOneWidget);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // 7. Open Local engine screen & verify both Light and Medium specs (<2 GB)
    await tester.tap(find.byTooltip('Local engine'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Qwen2.5 0.5B Instruct'), findsOneWidget);
    expect(find.text('Qwen2.5 1.5B Instruct'), findsOneWidget);
    for (final m in kLocalModels) {
      expect(m.sizeBytes, lessThan(2 * 1024 * 1024 * 1024));
    }
  });

  testWidgets('Lite Visuals + Landscape (800x400), Quick Memory, Search & Audit Export', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadDemoPersona(seed: 42);
    await provider.toggleLiteVisuals(true);

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pumpAndSettle();

    // Verify Timeline renders cleanly in landscape + Lite visuals
    expect(find.text('DIRECT EVIDENCE'), findsWidgets);

    // Add a real manual memory and verify realCount increments + Markdown/JSON export
    await provider.addManualMemory(
      text: 'Jury viva rehearsal',
      type: SourceType.voiceNote,
      placeName: 'Seminar Hall',
    );
    await tester.pumpAndSettle();
    expect(provider.realCount, equals(1));
    expect(provider.exportAuditMarkdown(), contains('[DIRECT EVIDENCE]'));
    expect(provider.exportAuditJson(), contains('AI_INFERRED'));

    // Filter Timeline via search box
    await tester.enterText(find.byType(TextField).first, 'presentation');
    await tester.pumpAndSettle();
    expect(find.textContaining('presentation'), findsWidgets);
  });

  testWidgets('1-tap Light Mode <-> Dark Mode toggle works across all 3D screens without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadDemoPersona(seed: 42);

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pump(const Duration(milliseconds: 300));

    // Default is Dark Mode -> tap sun icon to switch to Light Mode
    expect(provider.darkMode, isTrue);
    await tester.tap(find.byTooltip('Switch to Light Mode'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(provider.darkMode, isFalse);

    // Traverse Timeline, Ask, Conflicts, Graph in Light Mode
    expect(find.text('DIRECT EVIDENCE'), findsWidgets);
    await tester.tap(find.text('Conflicts').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Resolution Trust Hierarchy'), findsOneWidget);
    await tester.tap(find.text('Graph'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('3D Memory Helix Graph'), findsOneWidget);

    // Tap moon icon to switch back to Dark Mode
    await tester.tap(find.byTooltip('Switch to Dark Mode'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(provider.darkMode, isTrue);
  });

  testWidgets('Every interactive button responds on first tap (Detail, Override, Add Memory, Legend, Ask Chip)', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadDemoPersona(seed: 42);

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pumpAndSettle();

    // 1. Tap first DIRECT EVIDENCE card -> opens EventDetailScreen
    await tester.tap(find.text('DIRECT EVIDENCE').first);
    await tester.pumpAndSettle();
    expect(find.text('Event Evidence & Confidence'), findsOneWidget);
    expect(find.text('Why This Confidence?'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 2. Tap Interactive Walkthrough & Legend (?) button -> opens 20-step guide
    await tester.tap(find.byTooltip('Interactive Walkthrough & Legend'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('App Guide (1/20)'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    // 3. Tap Conflicts tab -> tap Override Policy button -> becomes OVERRIDDEN
    await tester.tap(find.text('Conflicts').last);
    await tester.pumpAndSettle();
    final overrideBtn = find.text('Override Policy').first;
    await tester.ensureVisible(overrideBtn);
    await tester.tap(overrideBtn);
    await tester.pumpAndSettle();
    expect(find.text('OVERRIDDEN'), findsWidgets);

    // 4. Tap Ask tab -> tap suggestion chip -> shows answer
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Where is my location?'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('latest verified location'), findsWidgets);
  });

  testWidgets('7-Day Trip Case Study steps Day 1 -> Day 7 interactively inside Flutter UI', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.startSevenDayTrip(day: 1);

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pumpAndSettle();

    expect(find.textContaining('Day 1'), findsWidgets);
    for (var next = 2; next <= 7; next++) {
      await tester.tap(find.text('+ Add Day $next/7'));
      await tester.pumpAndSettle();
      expect(provider.tripDayLoaded, equals(next));
    }
    expect(find.text('7/7 Complete'), findsOneWidget);
    expect(provider.result!.conflicts.length, greaterThanOrEqualTo(5));
    expect(provider.result!.inferred.length, greaterThanOrEqualTo(5));
  });
}
