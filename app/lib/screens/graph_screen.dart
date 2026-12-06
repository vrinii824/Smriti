import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../core/evaluator_mode.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/fractured_card.dart';
import '../ui/widgets/orbit_graph.dart';
import '../ui/widgets/spotlight_anchors.dart';
import 'event_detail_screen.dart';

enum _GalaxySheetTab { moments, checks, places }

/// Tab 3 · GALAXY — Full-Bleed Interactive 3D Memory Prism Stage paired with a
/// smooth DraggableScrollableSheet featuring a pinned non-scrolling switcher
/// for Moments, Reality Checks, and Visited Places.
class GraphScreen extends StatefulWidget {
  final ValueListenable<int>? openChecksSignal;
  const GraphScreen({super.key, this.openChecksSignal});

  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

class _GraphScreenState extends State<GraphScreen> {
  int? _dayIndex;
  _GalaxySheetTab _sheetTab = _GalaxySheetTab.moments;
  final _sheetCtrl = DraggableScrollableController();
  bool _sheetExpanded = false;

  @override
  void initState() {
    super.initState();
    widget.openChecksSignal?.addListener(_onOpenChecksRequested);
    _sheetCtrl.addListener(_onSheetScrolled);
  }

  @override
  void didUpdateWidget(covariant GraphScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.openChecksSignal != widget.openChecksSignal) {
      oldWidget.openChecksSignal?.removeListener(_onOpenChecksRequested);
      widget.openChecksSignal?.addListener(_onOpenChecksRequested);
    }
  }

  void _onOpenChecksRequested() {
    if (!mounted) return;
    setState(() => _sheetTab = _GalaxySheetTab.checks);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sheetCtrl.isAttached) {
        _sheetCtrl.animateTo(
          0.76,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _onSheetScrolled() {
    if (!_sheetCtrl.isAttached) return;
    final exp = _sheetCtrl.size > 0.66;
    if (exp != _sheetExpanded && mounted) {
      setState(() => _sheetExpanded = exp);
    }
  }

  void _collapseToGalaxy() {
    if (_sheetCtrl.isAttached) {
      _sheetCtrl.animateTo(
        0.44,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    widget.openChecksSignal?.removeListener(_onOpenChecksRequested);
    _sheetCtrl.removeListener(_onSheetScrolled);
    _sheetCtrl.dispose();
    super.dispose();
  }

  DateTime _localDay(DateTime utc, Duration offset) {
    final l = utc.add(offset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  String _shortDayLabel(DateTime d) {
    const wk = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${wk[d.weekday - 1]} ${d.day} ${mo[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (res == null || res.events.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Sync your phone or load a Story to explore your 3D Memory Galaxy.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant),
          ),
        ),
      );
    }

    final offset = state.config.utcOffset;
    final days = res.events.map((e) => _localDay(e.start, offset)).toSet().toList()..sort();
    // Default to the LATEST (today's) day instead of oldest!
    final idx = (_dayIndex ?? (days.length - 1)).clamp(0, days.length - 1);
    final selectedDay = days[idx];

    final dayEvents = res.events.where((e) => _localDay(e.start, offset) == selectedDay).toList();
    final verifiedDayCount = dayEvents.where((e) => !e.cancelled).length;
    final dayEventIds = dayEvents.map((e) => e.id).toSet();
    final dayInferred = res.inferred
        .where((inf) => _localDay(inf.start, offset) == selectedDay || inf.basedOnEventIds.any(dayEventIds.contains))
        .toList();
    final dayPlaces = dayEvents
        .where((e) => !e.cancelled)
        .map((e) => e.placeName)
        .whereType<String>()
        .toSet()
        .toList();

    final allPlacesCounts = <String, int>{};
    for (final ev in res.events) {
      if (ev.placeName != null && ev.placeName!.trim().isNotEmpty && !ev.cancelled) {
        allPlacesCounts[ev.placeName!] = (allPlacesCounts[ev.placeName!] ?? 0) + 1;
      }
    }
    final sortedPlaces = allPlacesCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final activeChecks = state.unresolvedCheckCount;
    final amberInk = isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309);

    final headerSubtitle = _sheetExpanded
        ? switch (_sheetTab) {
            _GalaxySheetTab.moments => '$verifiedDayCount verified · ${dayInferred.length} estimated on this day',
            _GalaxySheetTab.checks => activeChecks > 0
                ? '$activeChecks awaiting your call · tap to confirm'
                : 'All plans, photos & places agree cleanly',
            _GalaxySheetTab.places => '${sortedPlaces.length} verified places woven into your Story',
          }
        : 'Drag to orbit · tap any orb · $verifiedDayCount verified · ${dayInferred.length} estimated';

    return LayoutBuilder(
      builder: (context, constraints) {
        final stageBottom = (constraints.maxHeight * 0.36).clamp(160.0, constraints.maxHeight * 0.44);
        return Stack(
          children: [
            // Top stage: Full-bleed interactive 3D Memory Galaxy (auto-pauses when sheet covers it!)
            Positioned.fill(
              bottom: stageBottom,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF050811), Color(0xFF0A1226), Color(0xFF060912)]
                        : const [Color(0xFFEEF5FF), Color(0xFFF8FAFC), Color(0xFFE0ECFF)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _sheetExpanded
                                      ? switch (_sheetTab) {
                                          _GalaxySheetTab.moments => 'Moments ($verifiedDayCount verified)',
                                          _GalaxySheetTab.checks => 'Reality Checks',
                                          _GalaxySheetTab.places => 'Visited Places (${sortedPlaces.length})',
                                        }
                                      : '3D Memory Galaxy',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: cs.onSurface),
                                ),
                                Text(
                                  headerSubtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: cs.primary, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          if (_sheetExpanded)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  minimumSize: const Size(0, 30),
                                  padding: const EdgeInsets.symmetric(horizontal: 9),
                                ),
                                onPressed: _collapseToGalaxy,
                                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 15),
                                label: const Text('3D View', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                              ),
                            )
                          else if (state.showEvaluatorChrome) ...[
                            const SizedBox(width: 6),
                            const SmritiEvalBadge(topic: SmritiEvalTopic.galaxy3dGraph),
                          ],
                        ],
                      ),
                    ),

                    // Hide 3D orb legend cleanly when bottom sheet is expanded!
                    if (!_sheetExpanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              _legendDot(HelixTokens.evidenceGlow, 'Verified'),
                              _legendDot(HelixTokens.inferredGlow, 'Estimated'),
                              _legendDot(HelixTokens.conflict, 'Skipped'),
                              _legendDot(HelixTokens.accent, 'Place'),
                            ],
                          ),
                        ),
                      ),

                    if (!_sheetExpanded && days.length > 1)
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: days.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (_, i) {
                            final d = days[i];
                            return ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(_shortDayLabel(d), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                              selected: i == idx,
                              onSelected: (_) => setState(() => _dayIndex = i),
                            );
                          },
                        ),
                      ),
                    Expanded(
                      key: SpotlightAnchors.galaxyCanvas,
                      child: OrbitGraph(
                        events: dayEvents,
                        inferred: dayInferred,
                        places: dayPlaces,
                        utcOffset: offset,
                        liteMode: state.liteVisuals,
                        paused: _sheetExpanded,
                        onEventTap: (eventId) => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: eventId)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Draggable Inspector Sheet with PINNED header + tabs (zero clipped cards!)
            DraggableScrollableSheet(
              controller: _sheetCtrl,
              initialChildSize: 0.44,
              minChildSize: 0.34,
              maxChildSize: 0.88,
              builder: (ctx, scrollCtrl) => Container(
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Pinned non-scrolling drag handle + 3-tab switcher (supports dragging handle up/down smoothly!)
                    GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onVerticalDragUpdate: (d) {
                        if (!_sheetCtrl.isAttached || constraints.maxHeight <= 0) return;
                        final next = (_sheetCtrl.size - d.delta.dy / constraints.maxHeight).clamp(0.34, 0.88);
                        _sheetCtrl.jumpTo(next);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                        child: Column(
                          children: [
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: cs.outlineVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 11),
                            Row(
                              key: SpotlightAnchors.galaxyDrawerTabs,
                              children: [
                                _sheetPill('Moments', _GalaxySheetTab.moments, HelixTokens.evidence),
                                const SizedBox(width: 6),
                                _sheetPill(
                                  activeChecks > 0 ? 'Checks ($activeChecks)' : 'Checks',
                                  _GalaxySheetTab.checks,
                                  HelixTokens.conflict,
                                ),
                                const SizedBox(width: 6),
                                _sheetPill('Places (${sortedPlaces.length})', _GalaxySheetTab.places, HelixTokens.accent),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.55)),

                    // Scrollable tab content strictly below the pinned tab bar
                    Expanded(
                      child: ListView(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        children: [
                          if (_sheetTab == _GalaxySheetTab.moments) ...[
                            for (final ev in dayEvents) ...[
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: ev.id)),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: cs.outlineVariant),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidenceGlow,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ev.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                decoration: ev.cancelled ? TextDecoration.lineThrough : null,
                                                color: ev.cancelled ? cs.onSurfaceVariant : cs.onSurface,
                                              ),
                                            ),
                                            Text(
                                              '${_shortDayLabel(_localDay(ev.start, offset))} · ${hhmm(ev.start.add(offset))}–${hhmm(ev.end.add(offset))}'
                                              '${ev.placeName != null ? ' · ${ev.placeName}' : ''}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${(ev.confidence * 100).round()}%',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: ev.cancelled ? HelixTokens.conflict : HelixTokens.evidence,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (dayInferred.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'ESTIMATED BRIDGES (${dayInferred.length})',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.7,
                                  color: amberInk,
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (final inf in dayInferred) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: HelixTokens.inferred.withValues(alpha: isDark ? 0.10 : 0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.40)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.directions_walk_rounded, size: 16, color: amberInk),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              inf.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cs.onSurface),
                                            ),
                                            Text(
                                              '${hhmm(inf.start.add(offset))}–${hhmm(inf.end.add(offset))} · Deduced gap',
                                              style: TextStyle(fontSize: 11.2, color: cs.onSurfaceVariant),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${(inf.confidence * 100).round()}%',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: amberInk),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            ],
                          ] else if (_sheetTab == _GalaxySheetTab.checks) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'When your calendar & real life disagree, tell Smriti which one actually happened.',
                                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                                  ),
                                ),
                                if (state.showEvaluatorChrome) ...[
                                  const SizedBox(width: 6),
                                  const SmritiEvalBadge(topic: SmritiEvalTopic.realityCheck),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (res.conflicts.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 28),
                                child: Column(
                                  children: [
                                    const Icon(Icons.verified_rounded, size: 38, color: HelixTokens.evidenceGlow),
                                    const SizedBox(height: 8),
                                    Text('All signals agree!', style: TextStyle(fontWeight: FontWeight.w800, color: cs.onSurface)),
                                  ],
                                ),
                              )
                            else
                              for (final c in res.conflicts) ...[
                                _RealityCheckCard(
                                  conflict: c,
                                  acknowledged: state.acknowledgedConflicts.contains(c.id),
                                  liteMode: state.liteVisuals,
                                  onConfirmAuto: () {
                                    HapticFeedback.selectionClick();
                                    state.acknowledgeConflict(c.id);
                                    state.markJourneyStep('check');
                                  },
                                  onToggleOverride: () {
                                    HapticFeedback.selectionClick();
                                    state.toggleConflictOverride(c.id);
                                    state.markJourneyStep('check');
                                  },
                                ),
                                const SizedBox(height: 10),
                              ],
                          ] else ...[
                            if (sortedPlaces.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 28),
                                child: Center(
                                  child: Text('No places pinned yet — drop a GPS Check-In!', style: TextStyle(color: cs.onSurfaceVariant)),
                                ),
                              )
                            else
                              for (final entry in sortedPlaces) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: cs.outlineVariant),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: HelixTokens.accent.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(Icons.place_rounded, size: 19, color: HelixTokens.accent),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          entry.key,
                                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: cs.onSurface),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${entry.value} stop${entry.value == 1 ? '' : 's'}',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: HelixTokens.accent),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _sheetPill(String label, _GalaxySheetTab tab, Color accent) {
    final sel = _sheetTab == tab;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(HelixTokens.rPill),
        onTap: () => setState(() => _sheetTab = tab),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: sel ? accent.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(HelixTokens.rPill),
            border: Border.all(
              color: sel ? accent.withValues(alpha: 0.65) : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: sel ? accent : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _RealityCheckCard extends StatelessWidget {
  final Conflict conflict;
  final bool acknowledged;
  final bool liteMode;
  final VoidCallback onConfirmAuto;
  final VoidCallback onToggleOverride;

  const _RealityCheckCard({
    required this.conflict,
    required this.acknowledged,
    required this.liteMode,
    required this.onConfirmAuto,
    required this.onToggleOverride,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overridden = conflict.userOverride != null;
    final resolved = overridden || acknowledged;

    final kindTitle = switch (conflict.kind) {
      ConflictKind.cancelled => 'SKIPPED PLAN',
      ConflictKind.timeShift => 'TIME CHANGED',
      ConflictKind.impossibleLocation => 'GPS GLITCH CAUGHT',
    };
    final accent = switch (conflict.kind) {
      ConflictKind.cancelled => HelixTokens.conflict,
      ConflictKind.timeShift => HelixTokens.inferred,
      ConflictKind.impossibleLocation => const Color(0xFFEC4899),
    };
    final (confirmLabel, overrideLabel) = switch (conflict.kind) {
      ConflictKind.cancelled => ('✓ Yes, Skipped', 'Actually Went'),
      ConflictKind.impossibleLocation => ('✓ Ignore Glitch', 'Keep Place'),
      ConflictKind.timeShift => ('✓ Keep Actual', 'Use Planned'),
    };

    return FracturedCard(
      overridden: resolved,
      liteMode: liteMode,
      accentColor: accent,
      semanticsLabel: '$kindTitle: ${conflict.description}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                overridden
                    ? 'YOUR CALL APPLIED ✓'
                    : (acknowledged ? 'CONFIRMED ✓' : kindTitle),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  color: resolved ? HelixTokens.evidence : accent,
                ),
              ),
              const Spacer(),
              Icon(
                resolved ? Icons.verified_rounded : Icons.compare_arrows_rounded,
                size: 16,
                color: resolved ? HelixTokens.evidence : accent,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            conflict.description,
            style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w700, height: 1.35, color: cs.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            conflict.resolution,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          if (overridden)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
              onPressed: onToggleOverride,
              icon: const Icon(Icons.undo_rounded, size: 16),
              label: const Text('Revert to Auto', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            )
          else if (acknowledged)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
              onPressed: onToggleOverride,
              icon: const Icon(Icons.swap_horiz_rounded, size: 16),
              label: Text('Change ($overrideLabel)', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      backgroundColor: HelixTokens.evidence.withValues(alpha: 0.16),
                      foregroundColor: isDark ? HelixTokens.evidenceGlow : HelixTokens.evidence,
                    ),
                    onPressed: onConfirmAuto,
                    child: Text(confirmLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38)),
                    onPressed: onToggleOverride,
                    child: Text(overrideLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
