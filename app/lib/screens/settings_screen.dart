import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import 'walkthrough_guide_sheet.dart';

/// SQLite Layer Proof, Audit Export (Markdown + JSON), and Privacy Shield inspection.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final counts = state.dbCounts;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('SQLite Proof & Audit')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: HelixTokens.evidence.withValues(alpha: isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.45)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.verified_user_rounded, color: HelixTokens.evidenceGlow),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '100% On-Device Personal Processing',
                        style: TextStyle(fontWeight: FontWeight.w900, color: cs.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Your photos, voice notes, timeline, and Reality Check choices stay strictly inside local SQLite. '
                        'No personal data is ever uploaded. Internet access is used solely when you tap Download on an optional Offline Mind.',
                        style: TextStyle(fontSize: 12.5, height: 1.4, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // SQLite table audit (shows separate `events` vs `inferred_events` tables!)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.storage_rounded, size: 18, color: HelixTokens.accent),
                      const SizedBox(width: 8),
                      Text(
                        'Local SQLite Tables (6 Isolated Layers)',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: cs.onSurface),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final e in counts.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Text(
                            e.key,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: e.key == 'inferred_events'
                                  ? HelixTokens.inferred
                                  : (e.key == 'events' ? HelixTokens.evidence : cs.onSurface),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(HelixTokens.rPill),
                            ),
                            child: Text(
                              '${e.value} rows',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: cs.onSurface),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Audit Report Export
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined, color: HelixTokens.evidence),
                  title: const Text('Export Memory Proof (Markdown)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Copy full Verified vs Estimated report to clipboard'),
                  onTap: () async {
                    final md = state.exportAuditMarkdown();
                    await Clipboard.setData(ClipboardData(text: md));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Markdown Memory Proof copied to clipboard.')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.data_object_rounded, color: HelixTokens.accent),
                  title: const Text('Export Graph Snapshot (JSON)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Structured JSON with separate DIRECT_EVIDENCE & AI_INFERRED layers'),
                  onTap: () async {
                    final js = state.exportAuditJson();
                    await Clipboard.setData(ClipboardData(text: js));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('JSON snapshot copied to clipboard.')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.menu_book_rounded, color: HelixTokens.accentIndigo),
                  title: const Text('20-Step Guided Walkthrough', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Interactive tour of every Smriti feature'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => WalkthroughGuideSheet.show(context, liteMode: state.liteVisuals),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Dataset Switcher for Evaluators
          if (!kPlayStoreBuild)
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.school_rounded, color: HelixTokens.evidence),
                    title: const Text('Load Thursday Presentation Story', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Exact SNH-AD-05 hero case across all 8 modalities'),
                    onTap: () async {
                      await state.loadPresentationStory();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.flight_takeoff_rounded, color: HelixTokens.accent),
                    title: const Text('Load 7-Day Goa & Hampi Trip (Day 1 → 7)', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Step day-by-day through multi-day travel conflicts & Ask Q&A'),
                    onTap: () async {
                      await state.startSevenDayTrip(day: 1);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.science_outlined, color: HelixTokens.inferred),
                    title: const Text('Load 4-Day Campus Benchmark Story (Seed 42)', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${state.syntheticCount} sample signals · ${state.realCount} real items'),
                    onTap: () async {
                      await state.loadDemoPersona(seed: 42);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),

          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: HelixTokens.conflict,
              side: BorderSide(color: HelixTokens.conflict.withValues(alpha: 0.65)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (dCtx) => AlertDialog(
                  title: const Text('Wipe All Local Smriti Data?'),
                  content: const Text(
                    'This permanently clears all 6 local SQLite tables, recorded voice notes, and attached documents on this phone.',
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: const Text('Cancel')),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: HelixTokens.conflict, foregroundColor: Colors.white),
                      onPressed: () => Navigator.of(dCtx).pop(true),
                      child: const Text('Wipe Everything'),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) return;
              await state.clearAllData();
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Wipe All Local Smriti Data'),
          ),
        ],
      ),
    );
  }
}
