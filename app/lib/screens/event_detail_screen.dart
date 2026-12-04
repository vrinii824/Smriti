import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      LayerBadge.evidence(),
                      if (ev.cancelled) ...[
                        const SizedBox(width: 8),
                        LayerBadge.conflict(),
                      ],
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
                    style: const TextStyle(color: Color(0xFF475569), fontSize: 13.5),
                  ),
                  if (ev.place != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Centroid GPS: ${ev.place}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontFamily: 'monospace'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Confidence breakdown
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Why This Confidence?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text(
                        '${(ev.confidence * 100).round()}%',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.evidenceColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ev.confidence,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE2E8F0),
                      color: ev.cancelled ? AppTheme.conflictColor : AppTheme.evidenceColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final r in ev.reasons)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              r.effect,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: Theme.of(context).colorScheme.onSurface,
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
            const Text('Related Conflicts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final c in relatedConflicts)
              Card(
                color: AppTheme.conflictTint,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.description, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppTheme.primaryDark)),
                      const SizedBox(height: 4),
                      Text('Policy: ${c.policyApplied}', style: const TextStyle(fontSize: 12, color: Color(0xFF7F1D1D))),
                      Text('Resolution: ${c.resolution}', style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B))),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => state.toggleConflictOverride(c.id),
                        icon: Icon(c.userOverride == null ? Icons.edit_rounded : Icons.undo_rounded, size: 16),
                        label: Text(c.userOverride == null ? 'Override Policy' : 'Revert Override'),
                      ),
                    ],
                  ),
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
