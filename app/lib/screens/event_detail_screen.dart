import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../core/evaluator_mode.dart';
import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/depth_card.dart';
import '../ui/widgets/fractured_card.dart';
import '../ui/widgets/media_thumb.dart';

/// Moment Proof Detail screen — displays real photos (tap to zoom + OCR),
/// playable voice memos, open-in-viewer documents, live on-device AI Moment
/// Analysis, animated heuristic proof breakdown, Reality Checks, and sources.
class EventDetailScreen extends StatefulWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  String? _deepAiReply;
  bool _analyzing = false;
  StreamSubscription<String>? _aiSub;

  @override
  void dispose() {
    _aiSub?.cancel();
    super.dispose();
  }

  String _dateLabel(DateTime local) {
    const wk = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wk[local.weekday - 1]} ${local.day} ${mo[local.month - 1]} ${local.year}';
  }

  void _runDeepAnalysis(Event ev, LifeCacheProvider state, LocalAiProvider ai) {
    HapticFeedback.selectionClick();
    _aiSub?.cancel();
    setState(() {
      _deepAiReply = '';
      _analyzing = true;
    });
    _aiSub = ai.analyzeSingleMoment(ev: ev, cfg: state.config).listen(
      (chunk) {
        if (!mounted) return;
        setState(() {
          if (chunk.startsWith('\u0000REPLACE:')) {
            _deepAiReply = chunk.substring(9);
          } else {
            _deepAiReply = (_deepAiReply ?? '') + chunk;
          }
        });
      },
      onDone: () {
        if (mounted) setState(() => _analyzing = false);
      },
      onError: (_) {
        if (mounted) setState(() => _analyzing = false);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final ai = context.watch<LocalAiProvider>();
    final res = state.result;
    final ev = res?.events.where((e) => e.id == widget.eventId).firstOrNull;
    final cs = Theme.of(context).colorScheme;

    if (res == null || ev == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Moment Proof')),
        body: const Center(child: Text('Moment not found.')),
      );
    }

    final offset = state.config.utcOffset;
    final evIds = ev.evidence.map((e) => e.id).toSet();
    final relatedConflicts = res.conflicts.where((c) {
      final targetIds = c.kind == ConflictKind.cancelled ? [c.evidenceIds.first] : c.evidenceIds;
      return targetIds.any(evIds.contains);
    }).toList();
    final notesByEv = {for (final n in res.alignmentNotes) n.evidenceId: n.note};
    final voiceItem = ev.evidence.where((e) => e.type == SourceType.voiceNote && e.mediaPath != null).firstOrNull;
    final isFav = state.isFavorite(ev.id);
    final activeMood = state.moodFor(ev.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Moment Proof'),
        actions: [
          IconButton(
            tooltip: isFav ? 'Remove from Highlights' : 'Save as Highlight',
            icon: Icon(
              isFav ? Icons.star_rounded : Icons.star_outline_rounded,
              color: isFav ? const Color(0xFFFBBF24) : null,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              state.toggleFavorite(ev.id);
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text(
                      isFav ? 'Removed from ★ Highlights.' : '★ Saved to your Highlights!',
                    ),
                  ),
                );
            },
          ),
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: SmritiEvalBadge(topic: SmritiEvalTopic.confidenceMath),
          ),
          IconButton(
            tooltip: 'Copy Proof Summary',
            icon: const Icon(Icons.copy_all_rounded),
            onPressed: () async {
              final buf = StringBuffer()
                ..writeln('✓ ${ev.title}')
                ..writeln('Time: ${hhmm(ev.start.add(offset))} – ${hhmm(ev.end.add(offset))}')
                ..writeln('Place: ${ev.placeName ?? 'Recorded on-device'}')
                ..writeln('Verified Proof: ${(ev.confidence * 100).round()}%')
                ..writeln('Signals (${ev.evidence.length}): ${ev.evidence.map((e) => e.text).where((t) => t.isNotEmpty).join(' · ')}');
              await Clipboard.setData(ClipboardData(text: buf.toString()));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Moment proof copied to clipboard.')),
                );
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          DepthCard(
            confidence: ev.confidence,
            cancelled: ev.cancelled,
            liteMode: state.liteVisuals,
            semanticsLabel: 'Verified moment: ${ev.title}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      ev.cancelled ? Icons.event_busy_rounded : Icons.verified_rounded,
                      size: 16,
                      color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidenceGlow,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      ev.cancelled
                          ? 'SKIPPED PLAN'
                          : (ev.confidence < 0.75 ? 'SINGLE-SIGNAL MOMENT' : 'VERIFIED MOMENT'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        color: ev.cancelled
                            ? HelixTokens.conflict
                            : (ev.confidence < 0.75 ? HelixTokens.accent : HelixTokens.evidence),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  ev.title,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: cs.onSurface),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_dateLabel(ev.start.add(offset))} · ${hhmm(ev.start.add(offset))} – ${hhmm(ev.end.add(offset))}'
                  '${ev.placeName != null ? '  ·  ${ev.placeName}' : ''}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.2, fontWeight: FontWeight.w600),
                ),
                EvidencePhotoStrip(photoItems: ev.evidence, momentTitle: ev.title),
                if (voiceItem != null && voiceItem.mediaPath != null)
                  VoiceNotePlayBar(
                    label: voiceItem.text,
                    isPlaying: state.playingVoicePath == voiceItem.mediaPath,
                    onToggle: () => state.togglePlayVoice(voiceItem.mediaPath!),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Universal On-Device AI Analysis Card (instant + 1-tap Deep AI Reflect with active local LLM!)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 16, color: HelixTokens.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Smriti AI Analysis (${ai.hasActiveModel ? 'AI on-device' : 'Instant'})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: cs.onSurface),
                        ),
                      ),
                      if (ai.hasActiveModel) ...[
                        const SizedBox(width: 6),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: _analyzing ? null : () => _runDeepAnalysis(ev, state, ai),
                          child: Text(
                            _analyzing ? 'Analyzing…' : 'Deep Reflect',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (_deepAiReply != null && _deepAiReply!.trim().isNotEmpty)
                        ? _deepAiReply!.trim()
                        : LocalAiProvider.buildInstantMomentAnalysis(ev, _dateLabel(ev.start.add(offset)), offset),
                    style: TextStyle(fontSize: 13, height: 1.42, color: cs.onSurface),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 1-Tap Personal Memory Vibe Tagging (persisted privately on-device)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 15, color: HelixTokens.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'How did this moment feel?',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: cs.onSurface),
                        ),
                      ),
                      if (activeMood != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Saved',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final mood in const [
                        ('peak', '✨ Peak'),
                        ('grateful', '🔥 Grateful'),
                        ('chill', '☕ Chill'),
                        ('idea', '💡 Idea'),
                      ])
                        ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            mood.$2,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                          ),
                          selected: activeMood == mood.$1,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            state.setEventMood(ev.id, activeMood == mood.$1 ? null : mood.$1);
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Animated Proof Confidence Breakdown
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Why Smriti Trusts This (Heuristic)',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: cs.onSurface),
                        ),
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: ev.confidence * 100),
                        duration: HelixTokens.motionSlow,
                        curve: HelixTokens.easeOut,
                        builder: (_, val, _) => Text(
                          '${val.round()}%',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidence,
                          ),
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
                        backgroundColor: cs.surfaceContainerHighest,
                        color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidence,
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
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                                color: HelixTokens.accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(r.label, style: TextStyle(fontSize: 13, color: cs.onSurface)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (relatedConflicts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Reality Check', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cs.onSurface)),
            const SizedBox(height: 8),
            for (final c in relatedConflicts)
              Builder(
                builder: (ctx) {
                  final acknowledged = state.acknowledgedConflicts.contains(c.id);
                  final overridden = c.userOverride != null;
                  final resolved = overridden || acknowledged;
                  final (confirmLabel, overrideLabel) = switch (c.kind) {
                    ConflictKind.cancelled => ('✓ Yes, Skipped', 'Actually Went'),
                    ConflictKind.impossibleLocation => ('✓ Ignore Glitch', 'Keep Place'),
                    ConflictKind.timeShift => ('✓ Keep Actual', 'Use Planned'),
                  };
                  return FracturedCard(
                    overridden: resolved,
                    liteMode: state.liteVisuals,
                    semanticsLabel: 'Reality Check: ${c.description}',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.description, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: cs.onSurface)),
                        const SizedBox(height: 4),
                        Text(c.resolution, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                        const SizedBox(height: 10),
                        if (overridden)
                          OutlinedButton.icon(
                            onPressed: () => state.toggleConflictOverride(c.id),
                            icon: const Icon(Icons.undo_rounded, size: 16),
                            label: const Text('Revert to Auto'),
                          )
                        else if (acknowledged)
                          OutlinedButton.icon(
                            onPressed: () => state.toggleConflictOverride(c.id),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                            label: Text('Change ($overrideLabel)'),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    backgroundColor: HelixTokens.evidence.withValues(alpha: 0.16),
                                    foregroundColor: HelixTokens.evidence,
                                  ),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    state.acknowledgeConflict(c.id);
                                    state.markJourneyStep('check');
                                  },
                                  child: Text(confirmLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    state.toggleConflictOverride(c.id);
                                    state.markJourneyStep('check');
                                  },
                                  child: Text(overrideLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  );
                },
              ),
          ],

          const SizedBox(height: 14),
          Text(
            'Moments Combined Here (${ev.evidence.length})',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: cs.onSurface),
          ),
          const SizedBox(height: 8),
          for (final item in ev.evidence) ...[
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: HelixTokens.accent.withValues(alpha: 0.14),
                  child: Icon(_iconFor(item.type), color: HelixTokens.accent, size: 20),
                ),
                title: Text(
                  item.text.isEmpty ? _friendlyType(item.type) : item.text,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.8, color: cs.onSurface),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(
                      '${hhmm(item.tStart.add(offset))} · ${_friendlyType(item.type)}'
                      '${item.placeName != null ? ' · ${item.placeName}' : ''}',
                      style: TextStyle(fontSize: 11.8, color: cs.onSurfaceVariant),
                    ),
                    if (notesByEv.containsKey(item.id))
                      Text(
                        'Time adjusted automatically: ${notesByEv[item.id]}',
                        style: const TextStyle(fontSize: 11, color: HelixTokens.inferred),
                      ),
                  ],
                ),
                trailing: (item.type == SourceType.document && item.mediaPath != null)
                    ? FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () async {
                          final ok = await state.signals.openDocument(item.mediaPath!);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('No viewer app found for this document.')),
                            );
                          }
                        },
                        child: const Text('Open', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  String _friendlyType(SourceType t) => switch (t) {
        SourceType.photo => 'Camera Photo',
        SourceType.screenshot => 'Screenshot',
        SourceType.calendar => 'Calendar Plan',
        SourceType.message => 'Message / Note',
        SourceType.location => 'Location Signal',
        SourceType.voiceNote => 'Voice Memory',
        SourceType.appActivity => 'App Activity',
        SourceType.document => 'Document / File',
      };

  IconData _iconFor(SourceType t) => switch (t) {
        SourceType.photo => Icons.photo_camera_rounded,
        SourceType.screenshot => Icons.screenshot_rounded,
        SourceType.calendar => Icons.event_rounded,
        SourceType.message => Icons.chat_bubble_rounded,
        SourceType.location => Icons.place_rounded,
        SourceType.voiceNote => Icons.mic_rounded,
        SourceType.appActivity => Icons.apps_rounded,
        SourceType.document => Icons.description_rounded,
      };
}
