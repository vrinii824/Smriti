import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/fractured_card.dart';
import '../widgets/layer_badge.dart';

/// Displays all detected contradictions as visually fractured [FracturedCard]s
/// varied by [ConflictKind], with a compact before/after time strip, concise
/// policy label, persistent SQLite override, and raw ID tucked into Details.
class ConflictsScreen extends StatelessWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final conflicts = state.result?.conflicts ?? const <Conflict>[];
    final evById = {for (final e in state.evidence) e.id: e};
    final offset = state.config.utcOffset;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Resolution Trust Hierarchy', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: cs.onSurface)),
                const SizedBox(height: 4),
                Text(
                  'User Override  >  Observed (Photo / GPS)  >  Claimed (Msg)  >  Planned (Cal)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Conflicts vary by kind; overriding heals the fracture and persists across restarts.',
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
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
                Icon(Icons.check_circle_outline_rounded, size: 48, color: HelixTokens.evidenceGlow),
                SizedBox(height: 10),
                Text('No contradictions detected', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ],
            ),
          )
        else
          for (final c in conflicts) ...[
            _buildConflictCard(context, state, c, evById, offset, isDark),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildConflictCard(
    BuildContext context,
    LifeCacheProvider state,
    Conflict c,
    Map<String, Evidence> evById,
    Duration offset,
    bool isDark,
  ) {
    final cs = Theme.of(context).colorScheme;
    final kindColor = _kindColor(c.kind);
    final activeAccent = c.userOverride != null ? HelixTokens.accent : kindColor;
    final strip = _beforeAfterStrip(c, evById, offset);

    return FracturedCard(
      overridden: c.userOverride != null,
      liteMode: state.liteVisuals,
      accentColor: kindColor,
      semanticsLabel: 'Conflict ${_kindLabel(c.kind)}: ${c.description}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LayerBadge(
                label: _kindLabel(c.kind),
                color: activeAccent,
                background: activeAccent.withValues(alpha: isDark ? 0.22 : 0.14),
                icon: c.userOverride != null ? Icons.gavel_rounded : _kindIcon(c.kind),
              ),
              if (c.userOverride != null)
                const Text(
                  'OVERRIDDEN',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: HelixTokens.accent),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Tiny before/after time/signal comparison strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: activeAccent.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(HelixTokens.rSm),
              border: Border.all(color: activeAccent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(_kindIcon(c.kind), size: 15, color: activeAccent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strip,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            c.description,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.35, color: cs.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            'Policy: ${_shortPolicy(c.kind)} · ${c.resolution}',
            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => state.toggleConflictOverride(c.id),
                icon: Icon(c.userOverride == null ? Icons.tune_rounded : Icons.undo_rounded, size: 17),
                label: Text(c.userOverride == null ? 'Override Policy' : 'Revert to Policy'),
              ),
              TextButton(
                onPressed: () => _showDetails(context, c, strip),
                child: const Text('Details', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _beforeAfterStrip(Conflict c, Map<String, Evidence> evById, Duration offset) {
    final linked = c.evidenceIds.map((id) => evById[id]).whereType<Evidence>().toList()
      ..sort((a, b) => a.tStart.compareTo(b.tStart));
    if (linked.length >= 2) {
      final first = linked.first;
      final last = linked.last;
      final t0 = hhmm(first.tStart.add(offset));
      final t1 = hhmm(last.tStart.add(offset));
      final s0 = _shortSource(first.type);
      final s1 = _shortSource(last.type);
      return switch (c.kind) {
        ConflictKind.cancelled => '$s0 $t0  →  Cancelled ($s1 $t1)',
        ConflictKind.timeShift => '$s0 $t0  →  Observed $t1 ($s1)',
        ConflictKind.impossibleLocation =>
          '${first.placeName ?? s0} $t0  →  ${last.placeName ?? s1} $t1',
      };
    }
    return switch (c.kind) {
      ConflictKind.cancelled => 'Planned Calendar  →  Cancelled',
      ConflictKind.timeShift => 'Planned Time  →  Observed Time Shift',
      ConflictKind.impossibleLocation => 'Planned Place  →  Observed GPS Place',
    };
  }

  String _shortSource(SourceType t) => switch (t) {
        SourceType.calendar => 'Calendar',
        SourceType.photo => 'Photo',
        SourceType.location => 'GPS',
        SourceType.message => 'Message',
        SourceType.appActivity => 'App',
        SourceType.voiceNote => 'Note',
        SourceType.document => 'Doc',
        SourceType.screenshot => 'Screen',
      };

  String _shortPolicy(ConflictKind k) => switch (k) {
        ConflictKind.cancelled => 'Message > Calendar',
        ConflictKind.timeShift => 'Observed > Planned',
        ConflictKind.impossibleLocation => 'GPS/Photo > Calendar',
      };

  Color _kindColor(ConflictKind k) => switch (k) {
        ConflictKind.cancelled => const Color(0xFFF43F5E),
        ConflictKind.timeShift => const Color(0xFFF59E0B),
        ConflictKind.impossibleLocation => const Color(0xFFEC4899),
      };

  IconData _kindIcon(ConflictKind k) => switch (k) {
        ConflictKind.cancelled => Icons.event_busy_rounded,
        ConflictKind.timeShift => Icons.schedule_rounded,
        ConflictKind.impossibleLocation => Icons.wrong_location_rounded,
      };

  String _kindLabel(ConflictKind k) => switch (k) {
        ConflictKind.cancelled => 'CANCELLED PLAN',
        ConflictKind.timeShift => 'TIME SHIFT',
        ConflictKind.impossibleLocation => 'LOCATION MISMATCH',
      };

  Future<void> _showDetails(BuildContext context, Conflict c, String strip) async {
    final cs = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surface,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_kindLabel(c.kind), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: cs.onSurface)),
            const SizedBox(height: 8),
            Text(strip, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: cs.primary)),
            const SizedBox(height: 8),
            Text(c.description, style: TextStyle(fontSize: 13.5, height: 1.4, color: cs.onSurface)),
            const SizedBox(height: 8),
            Text('Policy Applied: ${c.policyApplied}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
            Text('Active Resolution: ${c.resolution}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: cs.onSurface)),
            const SizedBox(height: 10),
            Text(
              'Conflict ID: ${c.id} · Linked evidence: ${c.evidenceIds.join(", ")}',
              style: TextStyle(fontSize: 11.5, fontFamily: 'monospace', color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
