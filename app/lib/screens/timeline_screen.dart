import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/depth_card.dart';
import '../ui/widgets/fractured_card.dart';
import '../ui/widgets/ghost_card.dart';
import '../ui/widgets/time_tunnel.dart';
import '../widgets/layer_badge.dart';
import 'event_detail_screen.dart';
import 'walkthrough_guide_sheet.dart';

enum _LayerFilter { all, evidenceOnly, inferredOnly, realOnly }

/// Signature "Memory Helix" 3D Timeline Screen:
///  * Z-axis perspective [TimeTunnel] (with quick 3D Tunnel / Flat List toggle)
///  * [DepthCard] crystal glass for DIRECT EVIDENCE (thickness/glow ~ confidence)
///  * [GhostCard] dashed wireframe for AI-INFERRED gaps (never mixed with evidence)
///  * [FracturedCard] cracked coral-red glass for events with active CONFLICTS
///  * Always-reachable Evidence vs Inferred vs Conflict visual legend
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  DateTime? _selectedDay;
  _LayerFilter _filter = _LayerFilter.all;
  String _search = '';
  bool _tunnelMode = true;
  bool _headerCollapsed = false;
  String _dailyBrief = '';
  StreamSubscription<String>? _briefSub;

  @override
  void dispose() {
    _briefSub?.cancel();
    super.dispose();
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

  void _generateBrief(LifeCacheProvider state, LocalAiProvider ai, String scopeLabel, List<TimelineItem> items) {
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final ai = context.watch<LocalAiProvider>();
    final res = state.result;

    if (res == null || state.timeline.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                state.evaluationMode ? Icons.timeline_rounded : Icons.sensors_rounded,
                size: 54,
                color: state.evaluationMode ? HelixTokens.textMuted : HelixTokens.evidence,
              ),
              const SizedBox(height: 12),
              Text(
                state.evaluationMode ? 'No timeline events yet' : 'Production Mode (Real-Time Data)',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                state.evaluationMode
                    ? 'Load the synthetic persona or capture a memory to begin.'
                    : 'Running strictly on real device signals (0 synthetic items shown). Capture a live memory or switch to Evaluation Mode.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => _showQuickCapture(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Live Memory'),
                  ),
                  if (!state.evaluationMode)
                    OutlinedButton.icon(
                      onPressed: () => state.toggleEvaluationMode(true),
                      icon: const Icon(Icons.science_outlined),
                      label: const Text('Enable Evaluation Mode'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => state.loadDemoPersona(seed: 42),
                      icon: const Icon(Icons.bolt_rounded),
                      label: const Text('Load Demo Persona'),
                    ),
                ],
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
    final activeConflictByEvent = <String, Conflict>{};
    for (final c in res.conflicts) {
      if (c.userOverride != null) continue;
      for (final eid in c.evidenceIds) {
        final ev = res.eventContaining(eid);
        if (ev != null) activeConflictByEvent[ev.id] = c;
      }
    }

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

    final isCompactHeight = MediaQuery.sizeOf(context).height < 520;
    final useLiteTunnel = state.liteVisuals || !_tunnelMode || isCompactHeight;

    Widget buildTimelineCard(BuildContext ctx, int idx, bool isFocused) {
      final cs = Theme.of(ctx).colorScheme;
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final it = filtered[idx];
      final t0 = hhmm(it.start.add(offset));
      final t1 = hhmm(it.end.add(offset));
      final dayStr = _dayLabel(_localDay(it.start, offset));
      final range = '$dayStr · $t0–$t1';

      if (it.layer == Layer.inferred) {
        final inf = infById[it.id]!;
        final pct = (inf.confidence * 100).round();
        final amberInk = isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309);
        return GhostCard(
          liteMode: state.liteVisuals,
          semanticsLabel: 'AI-inferred ${inf.kind.name}: ${inf.title}, $pct percent confidence. ${inf.rationale}',
          onTap: () => _showInferredRationale(ctx, inf, range),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  LayerBadge.inferred(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: HelixTokens.inferred.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      inf.kind == InferenceKind.travel ? 'TRAVEL GAP' : 'ROUTINE GAP',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: amberInk),
                    ),
                  ),
                  Text(
                    '$pct% (cap 60%)',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: amberInk),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                inf.title,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: cs.onSurface),
              ),
              const SizedBox(height: 3),
              Text(range, style: TextStyle(fontSize: 12, color: amberInk)),
              const SizedBox(height: 6),
              Text(
                inf.rationale,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.2, height: 1.38, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        );
      }

      final ev = evById[it.id]!;
      final conflict = activeConflictByEvent[ev.id];
      final isAllSynthetic = ev.evidence.every((e) => e.synthetic);
      final pct = (ev.confidence * 100).round();

      final cardBody = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LayerBadge.evidence(),
              if (conflict != null) LayerBadge.conflict(),
              if (!isAllSynthetic)
                const LayerBadge(
                  label: 'REAL DEVICE',
                  color: HelixTokens.accentDeep,
                  background: Color(0x2638BDF8),
                  icon: Icons.phone_android_rounded,
                ),
              Text(
                '$pct%',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidence,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ev.title,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              decoration: ev.cancelled ? TextDecoration.lineThrough : null,
              color: ev.cancelled ? cs.onSurfaceVariant : cs.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule_rounded, size: 14, color: cs.primary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(range, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.2, color: cs.onSurfaceVariant)),
                  ),
                ],
              ),
              if (ev.placeName != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.place_outlined, size: 14, color: cs.primary),
                    const SizedBox(width: 2),
                    Flexible(
                      child: Text(ev.placeName!, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.2, color: cs.onSurfaceVariant)),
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
              for (final t in ev.evidence.map((e) => e.type).toSet())
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Text(
                    '${ev.evidence.where((e) => e.type == t).length} ${t.name}',
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ],
      );

      void openDetail() => Navigator.of(ctx).push(
            PageRouteBuilder(
              transitionDuration: HelixTokens.motionNormal,
              pageBuilder: (_, _, _) => EventDetailScreen(eventId: ev.id),
              transitionsBuilder: (_, anim, _, child) => FadeTransition(
                opacity: CurvedAnimation(parent: anim, curve: HelixTokens.easeOut),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.95, end: 1.0).animate(CurvedAnimation(parent: anim, curve: HelixTokens.easeOut)),
                  child: child,
                ),
              ),
            ),
          );

      if (conflict != null) {
        return FracturedCard(
          liteMode: state.liteVisuals,
          semanticsLabel: 'Conflict on direct evidence: ${ev.title}. ${conflict.description}',
          onTap: openDetail,
          child: cardBody,
        );
      }

      return DepthCard(
        confidence: ev.confidence,
        cancelled: ev.cancelled,
        isFocused: isFocused,
        liteMode: state.liteVisuals,
        semanticsLabel: 'Direct evidence: ${ev.title}, $pct percent confidence',
        onTap: openDetail,
        child: cardBody,
      );
    }

    return Stack(
      children: [
        Column(
          children: [
            // Collapsible Memory Helix Command Header (hides on scroll down, returns on scroll up)
            AnimatedSize(
              duration: HelixTokens.motionFast,
              curve: HelixTokens.easeOut,
              alignment: Alignment.topCenter,
              child: _headerCollapsed
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _MetricPill(label: 'Evidence', value: '${res.events.length}', color: HelixTokens.evidenceGlow),
                              const SizedBox(width: 6),
                              _MetricPill(label: 'Inferred', value: '${res.inferred.length}', color: HelixTokens.inferredGlow),
                              const SizedBox(width: 6),
                              _MetricPill(label: 'Conflicts', value: '${res.conflicts.length}', color: HelixTokens.conflict),
                              const SizedBox(width: 6),
                              IconButton.outlined(
                                visualDensity: VisualDensity.compact,
                                tooltip: _tunnelMode ? 'Switch to Flat List' : 'Switch to 3D Time Tunnel',
                                onPressed: () => setState(() => _tunnelMode = !_tunnelMode),
                                icon: Icon(_tunnelMode ? Icons.view_in_ar_rounded : Icons.view_agenda_outlined, size: 18),
                              ),
                              IconButton.outlined(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Interactive Walkthrough & Legend',
                                onPressed: () => WalkthroughGuideSheet.show(context, liteMode: state.liteVisuals),
                                icon: const Icon(Icons.help_outline_rounded, size: 18),
                              ),
                            ],
                          ),
                          // Healthy Engagement Strip: Memory Streak + Verified Truth Score + 1-Tap Flashback
                          if (res.events.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Builder(
                              builder: (ctx) {
                                final verified = res.events.where((e) => !e.cancelled).toList();
                                final avgTruth = verified.isEmpty
                                    ? 0
                                    : (verified.map((e) => e.confidence).reduce((a, b) => a + b) / verified.length * 100).round();
                                final topEvent = verified.isNotEmpty
                                    ? (verified.toList()..sort((a, b) => b.confidence.compareTo(a.confidence))).first
                                    : res.events.first;
                                final streakDays = days.length;
                                final isDark = Theme.of(ctx).brightness == Brightness.dark;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(HelixTokens.rSm),
                                  onTap: () => Navigator.of(ctx).push(
                                    MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: topEvent.id)),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(HelixTokens.rSm),
                                      gradient: LinearGradient(
                                        colors: isDark
                                            ? [HelixTokens.inferred.withValues(alpha: 0.16), HelixTokens.accent.withValues(alpha: 0.14)]
                                            : [const Color(0xFFFFFBEB), const Color(0xFFF0F9FF)],
                                      ),
                                      border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.4)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.local_fire_department_rounded, size: 16, color: HelixTokens.inferred),
                                        const SizedBox(width: 5),
                                        Text(
                                          '${streakDays}d Streak · $avgTruth% Truth',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: Theme.of(ctx).colorScheme.onSurface,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '✨ Flashback: ${topEvent.title}',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: HelixTokens.accent,
                                            ),
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right_rounded, size: 16, color: HelixTokens.accent),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                          if (state.tripDayLoaded > 0) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: HelixTokens.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(HelixTokens.rSm),
                                border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.45)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.flight_takeoff_rounded, size: 17, color: HelixTokens.accent),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      kTripDayTitles[state.tripDayLoaded - 1],
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (state.tripDayLoaded < 7)
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(48, 34),
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                      ),
                                      onPressed: state.loading ? null : () => state.addNextTripDay(),
                                      child: Text('+ Add Day ${state.tripDayLoaded + 1}/7', style: const TextStyle(fontSize: 12)),
                                    )
                                  else
                                    const Text('7/7 Complete', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: HelixTokens.evidence)),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 40,
                                  child: TextField(
                                    onChanged: (v) => setState(() => _search = v),
                                    style: const TextStyle(fontSize: 13),
                                    decoration: const InputDecoration(
                                      hintText: 'Filter timeline...',
                                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(minimumSize: const Size(48, 40)),
                                onPressed: () => _generateBrief(
                                  state,
                                  ai,
                                  activeDay == null ? 'All days' : _dayLabel(activeDay),
                                  filtered,
                                ),
                                icon: const Icon(Icons.memory_rounded, size: 16),
                                label: const Text('Local engine', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                          if (_dailyBrief.isNotEmpty || ai.isGenerating) ...[
                            const SizedBox(height: 8),
                            GhostCard(
                              color: HelixTokens.accent,
                              liteMode: state.liteVisuals,
                              semanticsLabel: 'Local engine Daily Brief',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: LayerBadge.localAi(
                                          ai.hasActiveModel ? 'LOCAL ENGINE BRIEF' : 'LOCAL ENGINE BRIEF (OFFLINE)',
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.close_rounded, size: 16),
                                        onPressed: () => setState(() => _dailyBrief = ''),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _dailyBrief.isEmpty ? 'Generating grounded local engine brief...' : _dailyBrief.trim(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.4,
                                      color: Theme.of(context).colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 38,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                ChoiceChip(
                                  label: const Text('All days', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                  selected: activeDay == null,
                                  onSelected: (_) => setState(() => _selectedDay = null),
                                ),
                                for (final d in days) ...[
                                  const SizedBox(width: 6),
                                  ChoiceChip(
                                    label: Text(_dayLabel(d), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                    selected: activeDay == d,
                                    onSelected: (_) => setState(() => _selectedDay = d),
                                  ),
                                ],
                                const SizedBox(width: 10),
                                _filterChip('Evidence', _LayerFilter.evidenceOnly),
                                const SizedBox(width: 6),
                                _filterChip('Inferred', _LayerFilter.inferredOnly),
                                if (state.hasReal) ...[
                                  const SizedBox(width: 6),
                                  _filterChip('Real (${state.realCount})', _LayerFilter.realOnly),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),

            // Always-reachable compact Visual Honesty Legend strip
            InkWell(
              onTap: () => _showLegend(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: const [
                    _LegendDot(color: HelixTokens.evidenceGlow, label: 'Solid = Evidence'),
                    _LegendDot(color: HelixTokens.inferredGlow, label: 'Ghost = Inferred', dashed: true),
                    _LegendDot(color: HelixTokens.conflict, label: 'Cracked = Conflict'),
                  ],
                ),
              ),
            ),

            // 3D Z-Axis Time Tunnel (or flat list in Lite / Compact mode)
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('No items match this filter.', style: TextStyle(color: HelixTokens.textMuted)))
                  : TimeTunnel(
                      itemCount: filtered.length,
                      liteMode: useLiteTunnel,
                      onScrollDirectionChanged: (down) {
                        if (mounted && _headerCollapsed != down) {
                          setState(() => _headerCollapsed = down);
                        }
                      },
                      itemBuilder: buildTimelineCard,
                    ),
            ),
          ],
        ),
        Positioned(
          right: 16,
          bottom: 14,
          child: FloatingActionButton.extended(
            isExtended: !_headerCollapsed,
            onPressed: () => _showQuickCapture(context),
            backgroundColor: HelixTokens.accent,
            foregroundColor: HelixTokens.bgVoid,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Memory', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, _LayerFilter f) => FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        selected: _filter == f,
        showCheckmark: false,
        onSelected: (sel) => setState(() => _filter = sel ? f : _LayerFilter.all),
      );

  Future<void> _showInferredRationale(BuildContext context, InferredEvent inf, String range) async {
    final cs = Theme.of(context).colorScheme;
    final pct = (inf.confidence * 100).round();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LayerBadge.inferred(),
                Text(
                  '${inf.kind == InferenceKind.travel ? 'TRAVEL GAP' : 'ROUTINE GAP'} · $pct% (cap 60%)',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: HelixTokens.inferred),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(inf.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: cs.onSurface)),
            const SizedBox(height: 4),
            Text(range, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            Text('Algorithmic Rationale', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: cs.onSurface)),
            const SizedBox(height: 4),
            Text(inf.rationale, style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurface)),
            const SizedBox(height: 12),
            Text(
              'Honesty Guardrail: Inferred gaps are generated deterministically from surrounding evidence and capped at 60% confidence. They are never merged into DIRECT EVIDENCE.',
              style: TextStyle(fontSize: 12, height: 1.4, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLegend(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: HelixTokens.bgMid,
      builder: (_) => const Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Memory Helix Visual Language', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            SizedBox(height: 12),
            Text('• Solid Crystal Glass = DIRECT EVIDENCE (glow & thickness scale with confidence).', style: TextStyle(height: 1.4)),
            SizedBox(height: 6),
            Text('• Dashed Hollow Ghost = AI-INFERRED gap (capped at 60%, never mixed with evidence).', style: TextStyle(height: 1.4, color: HelixTokens.inferredGlow)),
            SizedBox(height: 6),
            Text('• Cracked Coral Seam = CONFLICT detected (tap to view policy & override).', style: TextStyle(height: 1.4, color: HelixTokens.conflict)),
            SizedBox(height: 6),
            Text('• Faded Card = Cancelled / low-confidence planned-only entry.', style: TextStyle(height: 1.4, color: HelixTokens.textMuted)),
          ],
        ),
      ),
    );
  }

  Future<void> _showQuickCapture(BuildContext context) async {
    final textCtrl = TextEditingController();
    final placeCtrl = TextEditingController();
    var kind = SourceType.voiceNote;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: HelixTokens.bgMid,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Capture Direct Evidence Note', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              SegmentedButton<SourceType>(
                segments: const [
                  ButtonSegment(value: SourceType.voiceNote, label: Text('Note'), icon: Icon(Icons.mic_none_rounded)),
                  ButtonSegment(value: SourceType.document, label: Text('Doc'), icon: Icon(Icons.description_outlined)),
                  ButtonSegment(value: SourceType.message, label: Text('Msg'), icon: Icon(Icons.chat_bubble_outline)),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setModal(() => kind = s.first),
              ),
              const SizedBox(height: 12),
              TextField(controller: textCtrl, decoration: const InputDecoration(labelText: 'What happened?')),
              const SizedBox(height: 10),
              TextField(controller: placeCtrl, decoration: const InputDecoration(labelText: 'Place (optional)')),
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

class _MetricPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MetricPill({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? HelixTokens.bgGlass : Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(HelixTokens.rSm),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
            Text(label, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool dashed;
  const _LegendDot({required this.color, required this.label, this.dashed = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: dashed ? Colors.transparent : color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: color, width: 1.6),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}
