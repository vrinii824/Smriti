import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/layer_badge.dart';

/// Displays all detected contradictions with the documented resolution policy
/// (`User Override > Observed > Claimed > Planned`) and persistent SQLite overrides.
class ConflictsScreen extends StatelessWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final conflicts = state.result?.conflicts ?? const <Conflict>[];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: const Padding(
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Resolution Trust Hierarchy', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                SizedBox(height: 4),
                Text(
                  'User Override  >  Observed (Photo / GPS)  >  Claimed (Message)  >  Planned (Calendar)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.primary),
                ),
                SizedBox(height: 4),
                Text(
                  'Every override is persisted in SQLite by deterministic conflict ID and survives app restarts.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (conflicts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(Icons.check_circle_outline_rounded, size: 48, color: AppTheme.evidenceColor),
                SizedBox(height: 10),
                Text('No contradictions detected', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ],
            ),
          )
        else
          for (final c in conflicts) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        LayerBadge(
                          label: _kindLabel(c.kind),
                          color: c.userOverride != null ? AppTheme.primary : AppTheme.conflictColor,
                          background: c.userOverride != null ? const Color(0xFFEFF6FF) : AppTheme.conflictTint,
                          icon: c.userOverride != null ? Icons.gavel_rounded : Icons.warning_amber_rounded,
                        ),
                        const Spacer(),
                        if (c.userOverride != null)
                          const Text(
                            'OVERRIDDEN',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.primary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(c.description, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.35)),
                    const SizedBox(height: 8),
                    Text('Policy: ${c.policyApplied}', style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569))),
                    const SizedBox(height: 2),
                    Text(
                      'Active resolution: ${c.resolution}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => state.toggleConflictOverride(c.id),
                          icon: Icon(c.userOverride == null ? Icons.tune_rounded : Icons.undo_rounded, size: 17),
                          label: Text(c.userOverride == null ? 'Override Policy' : 'Revert to Policy'),
                        ),
                        Text(
                          'ID: ${c.id}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontFamily: 'monospace'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  String _kindLabel(ConflictKind k) => switch (k) {
        ConflictKind.cancelled => 'CANCELLED PLAN',
        ConflictKind.timeShift => 'TIME SHIFT',
        ConflictKind.impossibleLocation => 'IMPOSSIBLE LOCATION',
      };
}
