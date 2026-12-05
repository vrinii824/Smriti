import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifecache_app/data/local_ai_service.dart';
import 'package:lifecache_app/main.dart';
import 'package:lifecache_app/state/lifecache_provider.dart';
import 'package:lifecache_core/lifecache_core.dart';

void main() {
  testWidgets('Narrow phone (360x780): Onboarding, Timeline, Ask, Conflicts, Insights, Local AI (<2GB)', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    final ai = LocalAiProvider();

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: ai));
    await tester.pumpAndSettle();

    // 1. First-run screen -> one-tap demo persona
    final loadBtn = find.text('Load Demo Persona (Instant)');
    expect(loadBtn, findsOneWidget);
    await tester.ensureVisible(loadBtn);
    await tester.tap(loadBtn);
    await tester.pumpAndSettle();

    // 2. Timeline renders SYNTHETIC + DIRECT EVIDENCE without AppBar overflow
    expect(find.text('SYNTHETIC'), findsOneWidget);
    expect(find.text('DIRECT EVIDENCE'), findsWidgets);

    // 3. Switch to Ask tab and run default query
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pumpAndSettle();
    expect(find.textContaining('presentation'), findsWidgets);

    // 4. Switch to Conflicts tab
    await tester.tap(find.text('Conflicts'));
    await tester.pumpAndSettle();
    expect(find.text('Resolution Trust Hierarchy'), findsOneWidget);

    // 5. Open Life Insights screen
    await tester.tap(find.byTooltip('Life Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Evidence Health'), findsOneWidget);
    expect(find.text('Time Spent by Place'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 6. Open Local AI Models screen & verify both Light and Medium models (<2 GB)
    await tester.tap(find.byTooltip('Local AI Models'));
    await tester.pumpAndSettle();
    expect(find.text('Qwen2.5 0.5B Instruct'), findsOneWidget);
    expect(find.text('Qwen2.5 1.5B Instruct'), findsOneWidget);
    for (final m in kLocalModels) {
      expect(m.sizeBytes, lessThan(2 * 1024 * 1024 * 1024));
    }
  });

  testWidgets('Dark Mode, Landscape rotation (800x400), Quick Memory, Search & Audit Export', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    await provider.loadDemoPersona(seed: 42);
    await provider.toggleDarkMode(true);

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: LocalAiProvider()));
    await tester.pumpAndSettle();

    // Verify Timeline renders cleanly in landscape + Dark Mode (scroll past hero header)
    expect(find.text('Experience Graph Summary'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(find.text('DIRECT EVIDENCE'), findsWidgets);

    // Add a real manual memory and verify realCount increments + Markdown export contains it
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
}
