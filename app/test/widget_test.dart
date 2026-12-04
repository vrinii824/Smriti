import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifecache_app/main.dart';
import 'package:lifecache_app/state/lifecache_provider.dart';

void main() {
  testWidgets('First-run one-tap demo persona populates timeline and Ask works', (tester) async {
    final provider = LifeCacheProvider();
    await provider.init(skipPersistence: true);

    await tester.pumpWidget(LifeCacheApp(provider: provider));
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
  });
}
