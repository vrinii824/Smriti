import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifecache_app/data/local_ai_service.dart';
import 'package:lifecache_app/main.dart';
import 'package:lifecache_app/state/lifecache_provider.dart';

void main() {
  testWidgets('First-run one-tap demo persona populates timeline, Ask, Conflicts, and Local AI Models', (tester) async {
    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);
    final ai = LocalAiProvider();

    await tester.pumpWidget(LifeCacheApp(provider: provider, aiProvider: ai));
    await tester.pumpAndSettle();

    // First-run screen shows one-tap button
    final loadBtn = find.text('Load Demo Persona (Instant)');
    expect(loadBtn, findsOneWidget);
    await tester.ensureVisible(loadBtn);
    await tester.tap(loadBtn);
    await tester.pumpAndSettle();

    // Timeline renders with SYNTHETIC badge and DIRECT EVIDENCE cards
    expect(find.text('SYNTHETIC'), findsOneWidget);
    expect(find.text('DIRECT EVIDENCE'), findsWidgets);

    // Switch to Ask tab and run default query
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
    await tester.pumpAndSettle();
    expect(find.textContaining('presentation'), findsWidgets);

    // Switch to Conflicts tab
    await tester.tap(find.text('Conflicts'));
    await tester.pumpAndSettle();
    expect(find.text('Resolution Trust Hierarchy'), findsOneWidget);

    // Open Local AI Models screen and verify both Light and Medium models (<2 GB)
    await tester.tap(find.text('Local AI'));
    await tester.pumpAndSettle();
    expect(find.text('Qwen2.5 0.5B Instruct'), findsOneWidget);
    expect(find.text('Qwen2.5 1.5B Instruct'), findsOneWidget);
    for (final m in kLocalModels) {
      expect(m.sizeBytes, lessThan(2 * 1024 * 1024 * 1024));
    }
  });
}
