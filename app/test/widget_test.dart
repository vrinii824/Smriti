import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifecache_app/data/local_ai_service.dart';
import 'package:lifecache_app/main.dart';
import 'package:lifecache_app/state/lifecache_provider.dart';

void main() {
  testWidgets('End-to-end flow: Onboarding, Timeline, Search, Ask, Conflicts, Insights, Local AI (<2GB)', (tester) async {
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

    // 2. Timeline renders SYNTHETIC + DIRECT EVIDENCE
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
    await tester.tap(find.text('Local AI'));
    await tester.pumpAndSettle();
    expect(find.text('Qwen2.5 0.5B Instruct'), findsOneWidget);
    expect(find.text('Qwen2.5 1.5B Instruct'), findsOneWidget);
    for (final m in kLocalModels) {
      expect(m.sizeBytes, lessThan(2 * 1024 * 1024 * 1024));
    }
  });
}
