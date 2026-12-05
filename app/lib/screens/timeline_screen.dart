import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/dashed_card.dart';
import '../widgets/layer_badge.dart';
import '../widgets/tilt_3d_card.dart';
import 'event_detail_screen.dart';
import 'models_screen.dart';

enum _LayerFilter { all, evidenceOnly, inferredOnly, realOnly }

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  DateTime? _selectedDay;
  _LayerFilter _filter = _LayerFilter.all;
  String _search = '';
  String _dailyBrief = '';
  StreamSubscription<String>? _briefSub;

  @override
  void dispose() {
    _briefSub?.cancel();
    super.dispose();
  }

  void _generateBrief(LifeCacheProvider state, LocalAiProvider ai, String scopeLabel, List<TimelineItem> items) {
    if (!ai.hasActiveModel) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ModelsScreen()));
      return;
    }
    _briefSub?.cancel();
    setState(() => _dailyBrief = '');
    _briefSub = ai
        .summarizeTimeline(
          scopeLabel: scopeLabel,
          items: items,
          conflicts: state.result?.conflicts ?? const [],
          cfg: state.config,
        )
        .listen((tok) {
      if (!mounted) return;
      setState(() => _dailyBrief += tok);
    });
  }

  DateTime _localDay(DateTime utc, Duration offset) {
    final l = utc.add(offset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  String _dayLabel(DateTime d) {
    const wk = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wk[d.weekday - 1]} ${d.day} ${mo[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    if (res == null || state.timeline.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.timeline_rounded, size: 52, color: Color(0xFF94A3B8)),
              const SizedBox(height: 12),
              const Text('No timeline events yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text(
                'Load the synthetic demo persona or import device photos to reconstruct your timeline.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => state.loadDemoPersona(seed: 42),
                icon: const Icon(Icons.bolt_rounded),
                label: const Text('Load Demo Persona'),
              ),
            ],
          ),
        ),
      );
    }

    final offset = state.config.utcOffset;
    final days = state.timeline.map((it) => _localDay(it.start, offset)).toSet().toList()..sort();
    final activeDay = (_selectedDay != null && days.contains(_selectedDay)) ? _selectedDay : null;

    final evById = {for (final ev in res.events) ev.id: ev};
    final infById = {for (final inf in res.inferred) inf.id: inf};
    final conflictEventIds = <String>{
      for (final c in res.conflicts)
        for (final eid in c.evidenceIds)
          if (res.eventContaining(eid) != null) res.eventContaining(eid)!.id,
    };

    final ai = context.watch<LocalAiProvider>();
    final qLower = _search.trim().toLowerCase();
    final filtered = state.timeline.where((it) {
      if (activeDay != null && _localDay(it.start, offset) != activeDay) return false;
      if (qLower.isNotEmpty &&
          !it.title.toLowerCase().contains(qLower) &&
          !it.subtitle.toLowerCase().contains(qLower)) {
        return false;
      }
      switch (_filter) {
        case _LayerFilter.all:
          return true;
        case _LayerFilter.evidenceOnly:
          return it.layer == Layer.evidence;
        case _LayerFilter.inferredOnly:
          return it.layer == Layer.inferred;
        case _LayerFilter.realOnly:
          final ev = evById[it.id];
          return ev != null && ev.evidence.any((e) => !e.synthetic);
      }
    }).toList();

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            // 3D Glassmorphic Command Hero + Filters
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tilt3DCard(
                      radius: 22,
                      padding: const EdgeInsets.all(16),
                      glowColor: const Color(0xFF2563EB),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF0369A1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.auto_graph_rounded, color: Color(0xFF38BDF8), size: 18),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'Experience Graph Summary',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${state.evidence.length} signals',
                                style: const TextStyle(color: Color(0xFFBAE6FD), fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _StatChip(label: 'Evidence', value: '${res.events.length}', color: const Color(0xFF34D399)),
                              const SizedBox(width: 8),
                              _StatChip(label: 'Inferred', value: '${res.inferred.length}', color: const Color(0xFFFBBF24)),
                              const SizedBox(width: 8),
                              _StatChip(label: 'Conflicts', value: '${res.conflicts.length}', color: const Color(0xFFF87171)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Instant search + Daily Local AI Brief
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 40,
                            child: TextField(
                              onChanged: (v) => setState(() => _search = v),
                              style: const TextStyle(fontSize: 13),
                              decoration: const InputDecoration(
                                hintText: 'Filter events or places...',
                                prefixIcon: Icon(Icons.search_rounded, size: 18),
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: () => _generateBrief(
                            state,
                            ai,
                            activeDay == null ? 'All days' : _dayLabel(activeDay),
                            filtered,
                          ),
                          icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                          label: Text(ai.hasActiveModel ? 'AI Brief' : 'Local AI', style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    if (_dailyBrief.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      DashedCard(
                        borderColor: AppTheme.localAiColor,
                        backgroundColor: AppTheme.localAiTint,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                LayerBadge.localAi('LOCAL AI DAILY BRIEF (NOT DIRECT EVIDENCE)'),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.close_rounded, size: 16),
                                  onPressed: () => setState(() => _dailyBrief = ''),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(_dailyBrief.trim(), style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppTheme.primaryDark)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    // Day chips
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ChoiceChip(
                            label: const Text('All days'),
                            selected: activeDay == null,
                            onSelected: (_) => setState(() => _selectedDay = null),
                          ),
                          for (final d in days) ...[
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(_dayLabel(d)),
                              selected: activeDay == d,
                              onSelected: (_) => setState(() => _selectedDay = d),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Layer filter chips
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _filterChip('All layers', _LayerFilter.all),
                          const SizedBox(width: 6),
                          _filterChip('Direct Evidence', _LayerFilter.evidenceOnly),
                          const SizedBox(width: 6),
                          _filterChip('AI-Inferred', _LayerFilter.inferredOnly),
                          if (state.hasReal) ...[
                            const SizedBox(width: 6),
                            _filterChip('Real Device (${state.realCount})', _LayerFilter.realOnly),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text('No items match this filter.', style: TextStyle(color: Color(0xFF64748B))),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final it = filtered[idx];
                    final t0 = hhmm(it.start.add(offset));
                    final t1 = hhmm(it.end.add(offset));
                    final dayStr = _dayLabel(_localDay(it.start, offset));

                    if (it.layer == Layer.inferred) {
                      final inf = infById[it.id]!;
                      return _InferredTimelineCard(
                        item: it,
                        inferred: inf,
                        timeRange: '$dayStr · $t0–$t1',
                      );
                    }

                    final ev = evById[it.id]!;
                    final hasConflict = conflictEventIds.contains(ev.id);
                    final isAllSynthetic = ev.evidence.every((e) => e.synthetic);
                    return _EvidenceTimelineCard(
                      event: ev,
                      timeRange: '$dayStr · $t0–$t1',
                      hasConflict: hasConflict,
                      isAllSynthetic: isAllSynthetic,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: ev.id)),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            onPressed: () => _showQuickCapture(context),
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Memory'),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, _LayerFilter f) => FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: _filter == f,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = f),
      );

  Future<void> _showQuickCapture(BuildContext context) async {
    final textCtrl = TextEditingController();
    final placeCtrl = TextEditingController();
    var kind = SourceType.voiceNote;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Capture Direct Evidence Note', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'Stored locally in SQLite as real (non-synthetic) direct evidence and immediately aligned into your timeline.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              SegmentedButton<SourceType>(
                segments: const [
                  ButtonSegment(value: SourceType.voiceNote, label: Text('Note'), icon: Icon(Icons.mic_none_rounded)),
                  ButtonSegment(value: SourceType.document, label: Text('Doc'), icon: Icon(Icons.description_outlined)),
                  ButtonSegment(value: SourceType.message, label: Text('Message'), icon: Icon(Icons.chat_bubble_outline)),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setModal(() => kind = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textCtrl,
                decoration: const InputDecoration(
                  labelText: 'What happened?',
                  hintText: 'e.g. Met mentor to review LifeCache architecture',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: placeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Place (optional)',
                  hintText: 'e.g. Seminar Hall',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  if (textCtrl.text.trim().isEmpty) return;
                  await context.read<LifeCacheProvider>().addManualMemory(
                        text: textCtrl.text,
                        type: kind,
                        placeName: placeCtrl.text,
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                icon: const Icon(Icons.check_rounded),
                label: const Text('Save to Timeline'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
                boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 8)],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                  Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFFCBD5E1)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EvidenceTimelineCard extends StatelessWidget {
  final Event event;
  final String timeRange;
  final bool hasConflict;
  final bool isAllSynthetic;
  final VoidCallback onTap;

  const _EvidenceTimelineCard({
    required this.event,
    required this.timeRange,
    required this.hasConflict,
    required this.isAllSynthetic,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (event.confidence * 100).round();
    return Tilt3DCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.all(14),
      glowColor: hasConflict ? AppTheme.conflictColor : AppTheme.evidenceColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LayerBadge.evidence(),
              if (hasConflict) ...[
                const SizedBox(width: 6),
                LayerBadge.conflict(),
              ],
              if (!isAllSynthetic) ...[
                const SizedBox(width: 6),
                const LayerBadge(
                  label: 'REAL DEVICE',
                  color: AppTheme.primary,
                  background: Color(0xFFEFF6FF),
                  icon: Icons.phone_android_rounded,
                ),
              ],
              const Spacer(),
              Text(
                '$pct%',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: event.cancelled ? AppTheme.conflictColor : AppTheme.evidenceColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            event.title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              decoration: event.cancelled ? TextDecoration.lineThrough : null,
              color: event.cancelled ? const Color(0xFF94A3B8) : Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule_rounded, size: 14, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      timeRange,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                    ),
                  ),
                ],
              ),
              if (event.placeName != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.place_outlined, size: 14, color: Color(0xFF64748B)),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(
                        event.placeName!,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final t in event.evidence.map((e) => e.type).toSet())
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${event.evidence.where((e) => e.type == t).length} ${t.name}',
                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InferredTimelineCard extends StatelessWidget {
  final TimelineItem item;
  final InferredEvent inferred;
  final String timeRange;
  const _InferredTimelineCard({required this.item, required this.inferred, required this.timeRange});

  @override
  Widget build(BuildContext context) {
    final pct = (inferred.confidence * 100).round();
    return DashedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LayerBadge.inferred(),
              Text(
                inferred.kind == InferenceKind.travel ? 'TRAVEL GAP' : 'ROUTINE GAP',
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
              ),
              Text(
                '$pct% (cap 60%)',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: AppTheme.inferredColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            inferred.title,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Color(0xFF78350F)),
          ),
          const SizedBox(height: 3),
          Text(timeRange, style: const TextStyle(fontSize: 12, color: Color(0xFF92400E))),
          const SizedBox(height: 6),
          Text(
            inferred.rationale,
            style: const TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xFF78350F)),
          ),
        ],
      ),
    );
  }
}
