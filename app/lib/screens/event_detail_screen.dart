import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/depth_card.dart';
import '../ui/widgets/fractured_card.dart';
import '../widgets/layer_badge.dart';

/// Shows full explainability for one DIRECT EVIDENCE event:
///  * Confidence score + every [ConfidenceReason] factor
///  * Tap-through source provenance for every backing [Evidence] item
///  * Any EXIF/clock alignment notes and related conflicts
class EventDetailScreen extends StatelessWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    final ev = res?.events.where((e) => e.id == eventId).firstOrNull;
    if (res == null || ev == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Detail')),
        body: const Center(child: Text('Event not found.')),
      );
    }

    final offset = state.config.utcOffset;
    final evIds = ev.evidence.map((e) => e.id).toSet();
    final relatedConflicts = res.conflicts.where((c) => c.evidenceIds.any(evIds.contains)).toList();
    final notesByEv = {for (final n in res.alignmentNotes) n.evidenceId: n.note};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Evidence & Confidence'),
        actions: [
          IconButton(
            tooltip: 'Copy Evidence Proof Card',
            icon: const Icon(Icons.copy_all_rounded),
            onPressed: () async {
              final buf = StringBuffer()
                ..writeln('[DIRECT EVIDENCE] ${ev.title}')
                ..writeln('Time: ${hhmm(ev.start.add(offset))} – ${hhmm(ev.end.add(offset))}')
                ..writeln('Place: ${ev.placeName ?? 'Unknown'}${ev.place != null ? ' ${ev.place}' : ''}')
                ..writeln('Confidence: ${(ev.confidence * 100).round()}%')
                ..writeln('Reasons: ${ev.reasons.map((r) => '${r.effect} ${r.label}').join('; ')}')
                ..writeln('Sources (${ev.evidence.length}): ${ev.evidence.map((e) => '${e.type.name}@${e.provenance.origin}').join(', ')}');
              await Clipboard.setData(ClipboardData(text: buf.toString()));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Evidence proof card copied to clipboard.')),
                );
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Hero(
            tag: 'ev-${ev.id}',
            child: Material(
              type: MaterialType.transparency,
              child: DepthCard(
                confidence: ev.confidence,
                cancelled: ev.cancelled,
                liteMode: state.liteVisuals,
                semanticsLabel: 'Direct evidence event: ${ev.title}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        LayerBadge.evidence(),
                        if (ev.cancelled) LayerBadge.conflict(),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      ev.title,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${hhmm(ev.start.add(offset))} – ${hhmm(ev.end.add(offset))}'
                      '${ev.placeName != null ? '  ·  ${ev.placeName}' : ''}',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13.5),
                    ),
                    if (ev.place != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Centroid GPS: ${ev.place}',
                        style: const TextStyle(fontSize: 12, color: HelixTokens.accent, fontFamily: 'monospace'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Animated Confidence Breakdown
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Why This Confidence?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: ev.confidence * 100),
                        duration: HelixTokens.motionSlow,
                        curve: HelixTokens.easeOut,
                        builder: (_, val, _) => Text(
                          '${val.round()}%',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: HelixTokens.evidenceGlow),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ev.confidence),
                    duration: HelixTokens.motionSlow,
                    curve: HelixTokens.easeOut,
                    builder: (_, val, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: val,
                        minHeight: 10,
                        backgroundColor: HelixTokens.bgVoid,
                        color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidenceGlow,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final r in ev.reasons)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 58,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: HelixTokens.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              r.effect,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: HelixTokens.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(r.label, style: const TextStyle(fontSize: 13))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (relatedConflicts.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Related Conflicts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final c in relatedConflicts)
              FracturedCard(
                overridden: c.userOverride != null,
                liteMode: state.liteVisuals,
                semanticsLabel: 'Conflict: ${c.description}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.description, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const SizedBox(height: 4),
                    Text('Policy: ${c.policyApplied}', style: const TextStyle(fontSize: 12, color: HelixTokens.textSecondary)),
                    Text('Resolution: ${c.resolution}', style: const TextStyle(fontSize: 12, color: HelixTokens.textPrimary)),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => state.toggleConflictOverride(c.id),
                      icon: Icon(c.userOverride == null ? Icons.edit_rounded : Icons.undo_rounded, size: 16),
                      label: Text(c.userOverride == null ? 'Override Policy' : 'Revert Override'),
                    ),
                  ],
                ),
              ),
          ],

          const SizedBox(height: 14),
          Text(
            'Backing Direct Evidence (${ev.evidence.length})',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final item in ev.evidence) ...[
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFEFF6FF),
                  child: Icon(_iconFor(item.type), color: AppTheme.primary, size: 20),
                ),
                title: Text(
                  item.text.isEmpty ? '${item.type.name} fix' : item.text,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(
                      '${hhmm(item.tStart.add(offset))} · ${item.provenance.origin} (${item.provenance.ref})'
                      '${item.synthetic ? ' · SYNTHETIC' : ' · REAL'}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                    if (item.geo != null)
                      Text('GPS: ${item.geo}', style: const TextStyle(fontSize: 11, fontFamily: 'monospace')),
                    if (notesByEv.containsKey(item.id))
                      Text(
                        'Clock audit: ${notesByEv[item.id]}',
                        style: const TextStyle(fontSize: 11, color: AppTheme.inferredColor),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  IconData _iconFor(SourceType t) => switch (t) {
        SourceType.photo => Icons.photo_camera_outlined,
        SourceType.screenshot => Icons.screenshot_rounded,
        SourceType.calendar => Icons.event_outlined,
        SourceType.message => Icons.chat_bubble_outline_rounded,
        SourceType.location => Icons.my_location_rounded,
        SourceType.voiceNote => Icons.mic_none_rounded,
        SourceType.appActivity => Icons.apps_rounded,
        SourceType.document => Icons.description_outlined,
      };
}
