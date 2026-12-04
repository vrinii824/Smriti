import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/layer_badge.dart';

/// Real-life Personal Insights & Evidence Health Dashboard.
/// Computed 100% on-device from reconstructed DIRECT EVIDENCE events.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    final cs = Theme.of(context).colorScheme;

    if (res == null || res.events.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Life Insights')),
        body: const Center(child: Text('Load timeline data to view insights.')),
      );
    }

    // 1. Time spent per place (non-cancelled stays)
    final placeMins = <String, int>{};
    var totalStayMins = 0;
    for (final ev in res.events) {
      if (ev.cancelled || ev.kind != EventKind.stay) continue;
      final mins = ev.end.difference(ev.start).inMinutes.clamp(1, 24 * 60);
      final name = ev.placeName ?? 'Unlabelled place';
      placeMins[name] = (placeMins[name] ?? 0) + mins;
      totalStayMins += mins;
    }
    final topPlaces = placeMins.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // 2. Source signal mix
    final sourceCounts = <SourceType, int>{};
    for (final e in state.evidence) {
      sourceCounts[e.type] = (sourceCounts[e.type] ?? 0) + 1;
    }
    final sortedSources = sourceCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    // 3. Evidence health score (% of timeline backed by direct evidence + avg confidence)
    final totalItems = res.events.length + res.inferred.length;
    final directRatio = totalItems == 0 ? 1.0 : res.events.length / totalItems;
    final avgConf = res.events.map((e) => e.confidence).reduce((a, b) => a + b) / res.events.length;
    final unresolvedConflicts = res.conflicts.where((c) => c.userOverride == null).length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Flexible(child: Text('Life Insights', overflow: TextOverflow.ellipsis)),
            if (state.hasSynthetic) ...[
              const SizedBox(width: 8),
              LayerBadge.synthetic(),
            ],
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Evidence Health Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Evidence Health', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      LayerBadge.evidence(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _KpiTile(
                        label: 'Direct Ratio',
                        value: '${(directRatio * 100).round()}%',
                        color: AppTheme.evidenceColor,
                      ),
                      const SizedBox(width: 10),
                      _KpiTile(
                        label: 'Avg Confidence',
                        value: '${(avgConf * 100).round()}%',
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 10),
                      _KpiTile(
                        label: 'Clock Fixes',
                        value: '${res.alignmentNotes.length}',
                        color: AppTheme.inferredColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$unresolvedConflicts policy-resolved conflict${unresolvedConflicts == 1 ? '' : 's'} · '
                    '${state.realCount} real & ${state.syntheticCount} synthetic signals processed locally.',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Top Places by Time Spent
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Time Spent by Place', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text(
                        '${(totalStayMins / 60).toStringAsFixed(1)} h tracked',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final entry in topPlaces.take(6)) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _fmtMins(entry.value),
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: totalStayMins == 0 ? 0 : (entry.value / totalStayMins).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: cs.surfaceContainerHighest,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Multimodal Signal Mix
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Multimodal Signal Mix', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in sortedSources)
                        Chip(
                          avatar: const Icon(Icons.sensors_rounded, size: 16),
                          label: Text('${s.key.name}: ${s.value}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtMins(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    return h == 0 ? '${m}m' : '${h}h ${m}m';
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _KpiTile({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
