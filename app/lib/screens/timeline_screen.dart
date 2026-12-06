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
import '../ui/widgets/ghost_card.dart';
import '../ui/widgets/media_thumb.dart';
import '../ui/widgets/smriti_hero_stage.dart';
import '../ui/widgets/spotlight_anchors.dart';
import 'daily_recap_screen.dart';
import 'day_film_screen.dart';
import 'event_detail_screen.dart';
import 'share_card_sheet.dart';

enum _StoryFilter { all, verified, estimated, checks, saved }

/// Tab 1 · STORY — Frameless Editorial Living Journal with 3 switchable 3D Hero
/// styles, glowing chronological timeline spine, interactive First Go-Through,
/// ★ Highlights & Mood Vibes, 1-tap Play Day Film, PNG Poster Sharing, and
/// the 2-second Memory Drop sheet.
class TimelineScreen extends StatefulWidget {
  final VoidCallback? onOpenChecks;
  final VoidCallback? onOpenAsk;
  const TimelineScreen({super.key, this.onOpenChecks, this.onOpenAsk});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  final _scrollCtrl = ScrollController();
  bool _isScrolled = false;
  DateTime? _selectedDay;
  _StoryFilter _filter = _StoryFilter.all;
  String _search = '';
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    final scrolled = _scrollCtrl.hasClients && _scrollCtrl.offset > 28;
    if (scrolled != _isScrolled && mounted) {
      setState(() => _isScrolled = scrolled);
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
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

  void _cycleHeroStyle(LifeCacheProvider state) {
    final vals = StoryHeroStyle.values;
    final next = vals[(vals.indexOf(state.heroStyle) + 1) % vals.length];
    state.setHeroStyle(next);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (res == null || state.timeline.isEmpty) {
      return _EmptyStoryView(
        onSyncPhone: () => _syncWithFeedback(context, state),
        onDropMemory: () => _showMemoryDropSheet(context),
        onLoadSample: () => state.loadPresentationStory(),
      );
    }

    final offset = state.config.utcOffset;
    final days = state.timeline.map((it) => _localDay(it.start, offset)).toSet().toList()..sort();
    final activeDay = (_selectedDay != null && days.contains(_selectedDay)) ? _selectedDay : null;

    final evById = {for (final ev in res.events) ev.id: ev};
    final infById = {for (final inf in res.inferred) inf.id: inf};
    final activeConflictByEvent = <String, Conflict>{};
    for (final c in res.conflicts) {
      if (c.userOverride != null || state.acknowledgedConflicts.contains(c.id)) continue;
      // Attach cancelled-plan warnings ONLY to the cancelled plan itself, not to
      // the unrelated stay where the cancellation text happened to be sent.
      final targetIds = c.kind == ConflictKind.cancelled
          ? [c.evidenceIds.first]
          : c.evidenceIds;
      for (final eid in targetIds) {
        final ev = res.eventContaining(eid);
        if (ev != null) activeConflictByEvent[ev.id] = c;
      }
    }

    final dayScoped = activeDay == null
        ? state.timeline
        : state.timeline.where((it) => _localDay(it.start, offset) == activeDay).toList();

    final qLower = _search.trim().toLowerCase();
    final filtered = dayScoped.where((it) {
      if (qLower.isNotEmpty &&
          !it.title.toLowerCase().contains(qLower) &&
          !it.subtitle.toLowerCase().contains(qLower)) {
        return false;
      }
      return switch (_filter) {
        _StoryFilter.all => true,
        _StoryFilter.verified => it.layer == Layer.evidence && !it.cancelled,
        _StoryFilter.estimated => it.layer == Layer.inferred,
        _StoryFilter.checks => it.layer == Layer.evidence && activeConflictByEvent.containsKey(it.id),
        _StoryFilter.saved => state.isFavorite(it.id),
      };
    }).toList();

    final verifiedEvents = dayScoped.where((i) => i.layer == Layer.evidence && !i.cancelled).toList();
    final estimatedCount = dayScoped.where((i) => i.layer == Layer.inferred).length;
    final avgTruth = verifiedEvents.isEmpty
        ? 0
        : (verifiedEvents.map((e) => e.confidence).reduce((a, b) => a + b) / verifiedEvents.length * 100).round();
    final activeChecks = state.unresolvedCheckCount;

    final heroTitle = activeDay != null
        ? _dayLabel(activeDay)
        : (state.showingTripStory
            ? 'Goa & Hampi · Day ${state.tripDayLoaded}/7'
            : (state.showingPresentationStory ? 'Presentation Day' : 'Your Living Story'));
    final heroSubtitle = verifiedEvents.isEmpty
        ? 'Tap + Drop below to save a voice note, photo, or place.'
        : '${verifiedEvents.length} verified moment${verifiedEvents.length == 1 ? '' : 's'} woven seamlessly across your phone.';

    return Stack(
      children: [
        CustomScrollView(
          controller: _scrollCtrl,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Signature 3-Style 3D Hero Stage
                    SmritiHeroStage(
                      style: state.heroStyle,
                      title: heroTitle,
                      subtitle: heroSubtitle,
                      verifiedCount: verifiedEvents.length,
                      estimatedCount: estimatedCount,
                      checkCount: activeChecks,
                      truthScorePct: avgTruth,
                      streakDays: days.length,
                      liteMode: state.liteVisuals,
                      onCycleStyle: () => _cycleHeroStyle(state),
                      onPlayFilm: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => DayFilmScreen(dayTitle: heroTitle, items: dayScoped),
                        ),
                      ),
                      onShareCard: () => ShareCardSheet.show(
                        context,
                        dayTitle: heroTitle,
                        items: dayScoped,
                      ),
                      trailingBadge: const SmritiEvalBadge(topic: SmritiEvalTopic.storyReconstruction),
                    ),

                    // Memorable Interactive "Your First Go-Through" 3-Step Ribbon (dismissible anytime)
                    if (!state.dismissedJourneyRibbon) ...[
                      const SizedBox(height: 10),
                      _FirstGoThroughCard(
                        doneSteps: state.journeyStepsDone,
                        onPlayFilm: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DayFilmScreen(dayTitle: heroTitle, items: dayScoped),
                          ),
                        ),
                        onOpenAsk: () {
                          HapticFeedback.selectionClick();
                          widget.onOpenAsk?.call();
                        },
                        onOpenChecks: () {
                          HapticFeedback.selectionClick();
                          if (widget.onOpenChecks != null) {
                            widget.onOpenChecks!();
                          } else {
                            setState(() => _filter = _StoryFilter.checks);
                          }
                        },
                        onStartTour: () {
                          HapticFeedback.selectionClick();
                          state.startInteractiveWalkthrough();
                        },
                        onDismiss: () {
                          HapticFeedback.selectionClick();
                          state.dismissJourneyRibbon();
                        },
                      ),
                    ],

                    // Google-Maps-Style Always-On Timeline Live Status / 24/7 Background Permission Banner
                    if (!state.showingPresentationStory && !state.showingTripStory) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: (state.permStatus.backgroundLocation ? HelixTokens.evidence : HelixTokens.accent)
                              .withValues(alpha: isDark ? 0.13 : 0.08),
                          borderRadius: BorderRadius.circular(HelixTokens.rMd),
                          border: Border.all(
                            color: (state.permStatus.backgroundLocation ? HelixTokens.evidence : HelixTokens.accent)
                                .withValues(alpha: 0.42),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              state.permStatus.backgroundLocation
                                  ? Icons.my_location_rounded
                                  : Icons.location_searching_rounded,
                              size: 17,
                              color: state.permStatus.backgroundLocation
                                  ? HelixTokens.evidenceGlow
                                  : HelixTokens.accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.permStatus.backgroundLocation
                                        ? 'Always-On Timeline Active (24/7)'
                                        : 'Enable Always-On Timeline',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w900, color: cs.onSurface),
                                  ),
                                  Text(
                                    state.permStatus.backgroundLocation
                                        ? 'Auto-logging your places & commutes privately on-device.'
                                        : 'Set Location to "Allow all the time" to record places & routes all day.',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, height: 1.25, color: cs.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (!state.permStatus.backgroundLocation)
                              FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                onPressed: () async {
                                  HapticFeedback.selectionClick();
                                  await state.enableAlwaysOnTimeline();
                                  if (context.mounted && state.statusMessage != null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(state.statusMessage!)),
                                    );
                                  }
                                },
                                child: const Text('Allow 24/7', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                              )
                            else
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Pin current location now',
                                onPressed: () async {
                                  HapticFeedback.selectionClick();
                                  final loc = await state.fetchAndSaveLiveLocation();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          loc != null
                                              ? 'Pinned live stop: ${loc.placeName ?? 'Current Spot'}'
                                              : 'Could not read fresh GPS fix right now.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.refresh_rounded, size: 18, color: HelixTokens.evidenceGlow),
                              ),
                          ],
                        ),
                      ),
                    ],

                    // Actionable Reality Checks Waiting Banner
                    if (activeChecks > 0) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(HelixTokens.rMd),
                        onTap: () {
                          if (widget.onOpenChecks != null) {
                            widget.onOpenChecks!();
                          } else {
                            setState(() => _filter = _StoryFilter.checks);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: HelixTokens.conflict.withValues(alpha: isDark ? 0.14 : 0.08),
                            borderRadius: BorderRadius.circular(HelixTokens.rMd),
                            border: Border.all(color: HelixTokens.conflict.withValues(alpha: 0.42)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.compare_arrows_rounded, size: 17, color: HelixTokens.conflict),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$activeChecks Reality Check${activeChecks == 1 ? '' : 's'} need your call',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: cs.onSurface),
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Review',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: HelixTokens.conflict,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.arrow_forward_rounded, size: 15, color: HelixTokens.conflict),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Incremental 7-Day Trip Banner (when active)
                    if (state.showingTripStory) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: HelixTokens.accent.withValues(alpha: isDark ? 0.14 : 0.10),
                          borderRadius: BorderRadius.circular(HelixTokens.rMd),
                          border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.42)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.flight_takeoff_rounded, size: 18, color: HelixTokens.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                kTripDayTitles[state.tripDayLoaded - 1],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: cs.onSurface),
                              ),
                            ),
                            if (state.tripDayLoaded < 7)
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                onPressed: state.loading ? null : () => state.addNextTripDay(),
                                child: Text('+ Day ${state.tripDayLoaded + 1}/7', style: const TextStyle(fontSize: 12)),
                              )
                            else
                              const Text(
                                '7/7 Complete',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: HelixTokens.evidence),
                              ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Date Switcher (collapses redundant "All Days" when only 1 day exists) + Search toggle
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 36,
                            child: days.length <= 1
                                ? Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: HelixTokens.accent.withValues(alpha: isDark ? 0.15 : 0.10),
                                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                                        border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.35)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.calendar_today_rounded, size: 13, color: HelixTokens.accent),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              days.isEmpty ? 'Today' : _dayLabel(days.first),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: cs.onSurface,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      ChoiceChip(
                                        label: const Text('All Days', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                        selected: activeDay == null,
                                        onSelected: (_) => setState(() => _selectedDay = null),
                                      ),
                                      for (final d in days) ...[
                                        const SizedBox(width: 6),
                                        ChoiceChip(
                                          label: Text(_dayLabel(d), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                          selected: activeDay == d,
                                          onSelected: (_) => setState(() => _selectedDay = d),
                                        ),
                                      ],
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.outlined(
                          key: SpotlightAnchors.recap14DayBtn,
                          visualDensity: VisualDensity.compact,
                          tooltip: '14-Day Daily Recap',
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const DailyRecapScreen()),
                            );
                          },
                          icon: const Icon(Icons.calendar_view_week_rounded, size: 18),
                        ),
                        const SizedBox(width: 4),
                        IconButton.outlined(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Search Story',
                          onPressed: () => setState(() {
                            _showSearch = !_showSearch;
                            if (!_showSearch) _search = '';
                          }),
                          icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded, size: 18),
                        ),
                      ],
                    ),

                    if (_showSearch) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 44,
                        child: TextField(
                          autofocus: true,
                          onChanged: (v) => setState(() => _search = v),
                          style: const TextStyle(fontSize: 13.5),
                          decoration: const InputDecoration(
                            hintText: 'Find a moment, place, or note...',
                            prefixIcon: Icon(Icons.search_rounded, size: 18),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),

                    // Filter Pills (compact density so ALL 4 chips fit 100% cleanly onscreen!)
                    SingleChildScrollView(
                      key: SpotlightAnchors.filterRow,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip('All', _StoryFilter.all, HelixTokens.accent),
                          const SizedBox(width: 5),
                          _filterChip('Verified ✓', _StoryFilter.verified, HelixTokens.evidence),
                          const SizedBox(width: 5),
                          _filterChip('Estimated ✦', _StoryFilter.estimated, HelixTokens.inferred),
                          if (state.favoriteEventIds.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            _filterChip(
                              '★ Saved (${state.favoriteEventIds.length})',
                              _StoryFilter.saved,
                              const Color(0xFFFBBF24),
                            ),
                          ],
                          if (activeChecks > 0) ...[
                            const SizedBox(width: 5),
                            _filterChip('Checks ($activeChecks)', _StoryFilter.checks, HelixTokens.conflict),
                          ],
                          if (state.showEvaluatorChrome) ...[
                            const SizedBox(width: 6),
                            const SmritiEvalBadge(topic: SmritiEvalTopic.evidenceVsInference),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),

            // Lazy-rendered Living Chronological Story Feed (120fps-smooth at 100+ items!)
            if (filtered.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 44, 16, 108),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      Icon(Icons.auto_awesome_outlined, size: 40, color: cs.onSurfaceVariant),
                      const SizedBox(height: 10),
                      Text(
                        'No moments match this filter.',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 16, 104),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, idx) {
                    final row = _buildMomentRow(
                      context: context,
                      state: state,
                      item: filtered[idx],
                      index: idx,
                      total: filtered.length,
                      evById: evById,
                      infById: infById,
                      activeConflictByEvent: activeConflictByEvent,
                      offset: offset,
                    );
                    if (idx == 0) {
                      return KeyedSubtree(key: SpotlightAnchors.firstMomentCard, child: row);
                    }
                    return row;
                  },
                ),
              ),
          ],
        ),

        // Clean Floating 2-Second Memory Drop FAB (hides while searching or keyboard open; collapses on scroll!)
        if (!_showSearch && MediaQuery.viewInsetsOf(context).bottom < 40)
          Positioned(
            right: 16,
            bottom: 14,
            child: FloatingActionButton.extended(
              key: SpotlightAnchors.dropMemoryFab,
              heroTag: 'smriti_drop_fab',
              isExtended: !_isScrolled,
              onPressed: () => _showMemoryDropSheet(context),
              backgroundColor: HelixTokens.accent,
              foregroundColor: HelixTokens.bgVoid,
              elevation: 6,
              icon: const Icon(Icons.add_rounded, size: 22),
              label: const Text('Drop Memory', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
      ],
    );
  }

  Widget _filterChip(String label, _StoryFilter f, Color accent) {
    final sel = _filter == f;
    return FilterChip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: sel ? accent : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      selected: sel,
      selectedColor: accent.withValues(alpha: 0.18),
      showCheckmark: false,
      onSelected: (_) => setState(() => _filter = sel ? _StoryFilter.all : f),
    );
  }

  Widget _buildMomentRow({
    required BuildContext context,
    required LifeCacheProvider state,
    required TimelineItem item,
    required int index,
    required int total,
    required Map<String, Event> evById,
    required Map<String, InferredEvent> infById,
    required Map<String, Conflict> activeConflictByEvent,
    required Duration offset,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t0 = hhmm(item.start.add(offset));
    final t1 = hhmm(item.end.add(offset));
    final dateStr = _dayLabel(_localDay(item.start, offset));
    final timeStr = '$dateStr · ${t0 == t1 ? t0 : '$t0 – $t1'}';
    final isLast = index == total - 1;

    if (item.layer == Layer.inferred) {
      final inf = infById[item.id]!;
      final pct = (inf.confidence * 100).round();
      final amberInk = isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309);
      return _TimelineSpineRow(
        nodeColor: HelixTokens.inferred,
        dashedRail: true,
        hollowNode: true,
        isFirst: index == 0,
        isLast: isLast,
        child: GhostCard(
          liteMode: state.liteVisuals,
          semanticsLabel: 'Estimated bridge: ${inf.title}, $pct percent',
          onTap: () => _showEstimatedRationale(context, inf, timeStr),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    inf.kind == InferenceKind.travel ? Icons.directions_walk_rounded : Icons.schedule_rounded,
                    size: 15,
                    color: amberInk,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'ESTIMATED BRIDGE · $timeStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: amberInk,
                      ),
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: amberInk),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                inf.title,
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: cs.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                'Estimated travel between places — tap to see why.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, height: 1.35),
              ),
            ],
          ),
        ),
      );
    }

    final ev = evById[item.id]!;
    final conflict = activeConflictByEvent[ev.id];
    final pct = (ev.confidence * 100).round();
    final isFav = state.isFavorite(ev.id);
    final moodText = switch (state.moodFor(ev.id)) {
      'peak' => '✨ Peak',
      'grateful' => '🔥 Grateful',
      'chill' => '☕ Chill',
      'idea' => '💡 Idea',
      _ => null,
    };
    final voiceItem = ev.evidence.where((e) => e.type == SourceType.voiceNote && e.mediaPath != null).firstOrNull;

    // Deduplicate generic "Camera Photo" repeats & headline duplicates so highlights stay sharp!
    final titleNorm = ev.title.trim().toLowerCase();
    final seenStepTexts = <String>{};
    final highlights = ev.observed
        .where((e) {
          final txt = e.text.trim();
          if (txt.isEmpty) return false;
          final low = txt.toLowerCase();
          if (low == 'camera photo' || low == 'screenshot captured') return false;
          if (low == titleNorm || titleNorm.contains(low) || low.startsWith(titleNorm)) return false;
          return seenStepTexts.add(low);
        })
        .take(3)
        .toList();

    // Universal Smriti AI Analysis over EVERY single moment (Voice, Note, Check-In, Doc, Photo, Msg, App, Cal!)
    final aiStoryComment = LocalAiProvider.buildInstantMomentAnalysis(ev, dateStr, offset);

    final isSingleSignal = !ev.cancelled && conflict == null && ev.confidence < 0.75;
    final badgeLabel = ev.cancelled
        ? 'SKIPPED'
        : (conflict != null
            ? 'REALITY CHECK'
            : (isSingleSignal ? 'SINGLE-SIGNAL' : 'VERIFIED'));
    final badgeColor = ev.cancelled || conflict != null
        ? HelixTokens.conflict
        : (isSingleSignal ? HelixTokens.accent : HelixTokens.evidence);
    final badgeIcon = ev.cancelled
        ? Icons.event_busy_rounded
        : (conflict != null
            ? Icons.bolt_rounded
            : (isSingleSignal ? Icons.radar_rounded : Icons.verified_rounded));

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top metadata line: Honest Tier · Time · Confidence %
        Row(
          children: [
            Icon(badgeIcon, size: 15, color: badgeColor),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                '$badgeLabel · $timeStr',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  color: badgeColor,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(HelixTokens.rPill),
              onTap: () {
                HapticFeedback.selectionClick();
                state.toggleFavorite(ev.id);
              },
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(
                  isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 18,
                  color: isFav ? const Color(0xFFFBBF24) : cs.onSurfaceVariant.withValues(alpha: 0.55),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(HelixTokens.rPill),
              ),
              child: Text(
                '$pct%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Title
        Text(
          ev.title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            decoration: ev.cancelled ? TextDecoration.lineThrough : null,
            color: ev.cancelled ? cs.onSurfaceVariant : cs.onSurface,
          ),
        ),

        // Place line
        if (ev.placeName != null) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.place_rounded, size: 14, color: cs.primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  ev.placeName!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ],

        // Crisp chronological sub-steps (deduplicated against headline!)
        if (highlights.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final h in highlights)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hhmm(h.tStart.add(offset)),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: cs.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      h.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
        ],

        // Real interactive photo thumbnails (tap any photo for full-screen zoom preview + OCR!)
        EvidencePhotoStrip(photoItems: ev.evidence, momentTitle: ev.title),

        // Visible Smriti AI Analysis over EVERY memory drop & auto-fetched moment
        const SizedBox(height: 9),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: HelixTokens.accent.withValues(alpha: isDark ? 0.11 : 0.07),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.28)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.auto_awesome_rounded, size: 13.5, color: HelixTokens.accent),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  aiStoryComment,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.8, height: 1.35, fontWeight: FontWeight.w600, color: cs.onSurface),
                ),
              ),
            ],
          ),
        ),

        // Playable recorded voice note bar
        if (voiceItem != null && voiceItem.mediaPath != null)
          VoiceNotePlayBar(
            label: voiceItem.text,
            isPlaying: state.playingVoicePath == voiceItem.mediaPath,
            onToggle: () => state.togglePlayVoice(voiceItem.mediaPath!),
          ),

        // Unambiguous 2-button Reality Check resolver
        if (conflict != null) ...[
          const SizedBox(height: 10),
          _InlineRealityCheckBox(
            conflict: conflict,
            onConfirmAuto: () {
              HapticFeedback.selectionClick();
              state.acknowledgeConflict(conflict.id);
              state.markJourneyStep('check');
            },
            onOverride: () {
              HapticFeedback.selectionClick();
              state.toggleConflictOverride(conflict.id);
              state.markJourneyStep('check');
            },
          ),
        ],

        // Modality pill strip (friendly icons + human names + optional personal mood vibe)
        const SizedBox(height: 9),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            if (moodText != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: HelixTokens.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.4)),
                ),
                child: Text(
                  moodText,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cs.onSurface),
                ),
              ),
            for (final t in ev.evidence.map((e) => e.type).toSet())
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_iconFor(t), size: 12, color: cs.primary),
                    const SizedBox(width: 4),
                    Text(
                      () {
                        final cnt = ev.evidence.where((e) => e.type == t).length;
                        return '$cnt ${_labelFor(t, cnt)}';
                      }(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );

    void openDetail() => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: ev.id)),
        );

    final card = conflict != null
        ? FracturedCard(
            liteMode: state.liteVisuals,
            semanticsLabel: 'Reality check on ${ev.title}',
            onTap: openDetail,
            child: body,
          )
        : DepthCard(
            confidence: ev.confidence,
            cancelled: ev.cancelled,
            liteMode: state.liteVisuals,
            semanticsLabel: 'Moment ${ev.title}, $pct percent confidence',
            onTap: openDetail,
            child: body,
          );

    return _TimelineSpineRow(
      nodeColor: isFav ? const Color(0xFFFBBF24) : badgeColor,
      dashedRail: false,
      hollowNode: ev.cancelled,
      isFirst: index == 0,
      isLast: isLast,
      child: card,
    );
  }

  IconData _iconFor(SourceType t) => switch (t) {
        SourceType.photo => Icons.photo_camera_rounded,
        SourceType.screenshot => Icons.screenshot_rounded,
        SourceType.calendar => Icons.event_rounded,
        SourceType.message => Icons.chat_bubble_rounded,
        SourceType.appActivity => Icons.apps_rounded,
        SourceType.location => Icons.place_rounded,
        SourceType.voiceNote => Icons.mic_rounded,
        SourceType.document => Icons.description_rounded,
      };

  String _labelFor(SourceType t, int count) {
    final s = count == 1 ? '' : 's';
    return switch (t) {
      SourceType.photo => 'Photo$s',
      SourceType.screenshot => 'Screen$s',
      SourceType.calendar => 'Plan$s',
      SourceType.message => 'Chat$s',
      SourceType.appActivity => 'App$s',
      SourceType.location => 'Place$s',
      SourceType.voiceNote => 'Voice$s',
      SourceType.document => 'Doc$s',
    };
  }

  Future<void> _syncWithFeedback(BuildContext context, LifeCacheProvider state) async {
    final msg = await state.syncRealPhoneSignals();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _showEstimatedRationale(BuildContext context, InferredEvent inf, String range) async {
    final cs = Theme.of(context).colorScheme;
    final pct = (inf.confidence * 100).round();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: HelixTokens.inferred, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'WHY SMRITI THINKS THIS · $pct%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: HelixTokens.inferred,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(inf.title, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: cs.onSurface)),
              const SizedBox(height: 3),
              Text(range, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
              const SizedBox(height: 12),
              Text(inf.rationale, style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurface)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: HelixTokens.inferred.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Honesty Promise: Estimated bridges are deduced from surrounding moments and capped at 60%. Smriti never mixes guesses with verified proof.',
                  style: TextStyle(fontSize: 12, height: 1.38, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMemoryDropSheet(BuildContext context) async {
    final noteCtrl = TextEditingController();
    final placeCtrl = TextEditingController();
    final provider = context.read<LifeCacheProvider>();
    var mode = 0; // 0 = Voice, 1 = Quick Note, 2 = Place Check-In, 3 = Document
    Timer? recTimer;
    var recSec = 0;

    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Theme.of(context).colorScheme.surface,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModal) {
            final state = ctx.watch<LifeCacheProvider>();
            final cs = Theme.of(ctx).colorScheme;
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Drop a Memory (2 Seconds)',
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: cs.onSurface),
                          ),
                        ),
                        const SmritiEvalBadge(topic: SmritiEvalTopic.memoryDropCapture),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Weaves automatically into the right place and time on your Story.',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _dropModeChip('Voice', Icons.mic_rounded, mode == 0, () => setModal(() => mode = 0)),
                          const SizedBox(width: 8),
                          _dropModeChip('Note', Icons.edit_note_rounded, mode == 1, () => setModal(() => mode = 1)),
                          const SizedBox(width: 8),
                          _dropModeChip('Check-In', Icons.my_location_rounded, mode == 2, () => setModal(() => mode = 2)),
                          const SizedBox(width: 8),
                          _dropModeChip('Document', Icons.attach_file_rounded, mode == 3, () => setModal(() => mode = 3)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (mode == 0) ...[
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Voice title (optional)',
                          hintText: 'e.g. Exam hint from professor',
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: state.isRecordingVoice ? HelixTokens.conflict : HelixTokens.accent,
                          foregroundColor: state.isRecordingVoice ? Colors.white : HelixTokens.bgVoid,
                          minimumSize: const Size(0, 52),
                        ),
                        onPressed: () async {
                          if (!state.isRecordingVoice) {
                            final ok = await state.startVoiceCapture();
                            if (ok) {
                              recSec = 0;
                              recTimer?.cancel();
                              recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
                                if (ctx.mounted) setModal(() => recSec++);
                              });
                            }
                          } else {
                            recTimer?.cancel();
                            await state.stopVoiceCaptureAndSave(
                              caption: noteCtrl.text,
                              placeName: placeCtrl.text,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          }
                        },
                        icon: Icon(state.isRecordingVoice ? Icons.stop_rounded : Icons.mic_rounded),
                        label: Text(
                          state.isRecordingVoice ? 'Stop & Save Voice (${recSec}s)' : 'Start Voice Recording',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ] else if (mode == 1) ...[
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'What happened?',
                          hintText: 'e.g. Great coffee with Priya after class',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: placeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Where? (optional)',
                          hintText: 'e.g. Campus Canteen',
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () async {
                          if (noteCtrl.text.trim().isEmpty) return;
                          await state.addManualMemory(
                            text: noteCtrl.text,
                            type: SourceType.message,
                            placeName: placeCtrl.text,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Save to My Story'),
                      ),
                    ] else if (mode == 2) ...[
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Optional check-in note',
                          hintText: 'e.g. Reached Hackathon venue',
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: state.loading
                            ? null
                            : () async {
                                await state.checkInCurrentLocation(note: noteCtrl.text);
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                        icon: const Icon(Icons.my_location_rounded),
                        label: const Text('Check In With Real GPS'),
                      ),
                    ] else ...[
                      TextField(
                        controller: noteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Label for receipt / PDF (optional)',
                          hintText: 'e.g. Flight boarding pass or handout',
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () async {
                          await state.attachDocumentFromPhone(note: noteCtrl.text);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.folder_open_rounded),
                        label: const Text('Pick PDF, Receipt or File'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      );
    } finally {
      recTimer?.cancel();
      // Safety net: if user dismissed the sheet while recording, stop MediaRecorder cleanly!
      if (provider.isRecordingVoice) {
        unawaited(provider.stopVoiceCaptureAndSave(caption: noteCtrl.text, placeName: placeCtrl.text));
      }
      noteCtrl.dispose();
      placeCtrl.dispose();
    }
  }

  Widget _dropModeChip(String label, IconData icon, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      avatar: Icon(icon, size: 16, color: selected ? HelixTokens.accent : null),
      label: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _InlineRealityCheckBox extends StatelessWidget {
  final Conflict conflict;
  final VoidCallback onConfirmAuto;
  final VoidCallback onOverride;

  const _InlineRealityCheckBox({
    required this.conflict,
    required this.onConfirmAuto,
    required this.onOverride,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (confirmLabel, overrideLabel) = switch (conflict.kind) {
      ConflictKind.cancelled => ('✓ Yes, Skipped', 'Actually Went'),
      ConflictKind.impossibleLocation => ('✓ Ignore Glitch', 'Keep Place'),
      ConflictKind.timeShift => ('✓ Keep Actual', 'Use Planned'),
    };

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: HelixTokens.conflict.withValues(alpha: isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HelixTokens.conflict.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.compare_arrows_rounded, size: 15, color: HelixTokens.conflict),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  conflict.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurface),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    backgroundColor: HelixTokens.evidence.withValues(alpha: 0.16),
                    foregroundColor: isDark ? HelixTokens.evidenceGlow : HelixTokens.evidence,
                  ),
                  onPressed: onConfirmAuto,
                  child: Text(confirmLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: onOverride,
                  child: Text(overrideLabel, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyStoryView extends StatelessWidget {
  final VoidCallback onSyncPhone;
  final VoidCallback onDropMemory;
  final VoidCallback onLoadSample;

  const _EmptyStoryView({
    required this.onSyncPhone,
    required this.onDropMemory,
    required this.onLoadSample,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_stories_rounded, size: 54, color: HelixTokens.accent),
            const SizedBox(height: 14),
            Text(
              'Ready to Rebuild Your Story',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: cs.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              'Sync your phone photos, calendar & place check-ins privately on-device — or explore Thursday\'s Presentation Story.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onSyncPhone,
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Sync My Real Phone'),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: onDropMemory,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Drop a Memory'),
                ),
                OutlinedButton.icon(
                  onPressed: onLoadSample,
                  icon: const Icon(Icons.school_rounded),
                  label: const Text('Explore Presentation Story'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Glowing vertical chronological timeline spine connecting every moment on Story
/// (O(1) single-pass Stack layout — zero double-pass IntrinsicHeight overhead!).
class _TimelineSpineRow extends StatelessWidget {
  final Color nodeColor;
  final bool dashedRail;
  final bool hollowNode;
  final bool isFirst;
  final bool isLast;
  final Widget child;

  const _TimelineSpineRow({
    required this.nodeColor,
    required this.dashedRail,
    required this.hollowNode,
    required this.isFirst,
    required this.isLast,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 18,
          child: CustomPaint(
            painter: _SpineRailPainter(
              color: nodeColor,
              dashed: dashedRail,
              hollowNode: hollowNode,
              isFirst: isFirst,
              isLast: isLast,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: 22, bottom: isLast ? 0 : 12),
          child: child,
        ),
      ],
    );
  }
}

class _SpineRailPainter extends CustomPainter {
  final Color color;
  final bool dashed;
  final bool hollowNode;
  final bool isFirst;
  final bool isLast;

  const _SpineRailPainter({
    required this.color,
    required this.dashed,
    required this.hollowNode,
    required this.isFirst,
    required this.isLast,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.45;
    const nodeY = 22.0;

    // Upper connector from previous card
    if (!isFirst) {
      canvas.drawLine(
        Offset(cx, 0),
        Offset(cx, nodeY - 7),
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..strokeWidth = 2.0,
      );
    }

    // Lower rail flowing cleanly to next card
    if (!isLast) {
      if (dashed) {
        final p = Paint()
          ..color = color.withValues(alpha: 0.55)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        double y = nodeY + 9;
        while (y < size.height) {
          canvas.drawLine(Offset(cx, y), Offset(cx, (y + 5).clamp(0, size.height)), p);
          y += 10;
        }
      } else {
        canvas.drawLine(
          Offset(cx, nodeY + 8),
          Offset(cx, size.height),
          Paint()
            ..shader = LinearGradient(
              colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.22)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ).createShader(Rect.fromLTRB(cx - 2, nodeY + 8, cx + 2, size.height))
            ..strokeWidth = 2.0,
        );
      }
    }

    // Glowing node orb
    canvas.drawCircle(
      Offset(cx, nodeY),
      8.0,
      Paint()..color = color.withValues(alpha: 0.20),
    );
    if (hollowNode) {
      canvas.drawCircle(
        Offset(cx, nodeY),
        4.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = color,
      );
    } else {
      canvas.drawCircle(Offset(cx, nodeY), 4.6, Paint()..color = color);
      canvas.drawCircle(Offset(cx, nodeY), 1.8, Paint()..color = Colors.white.withValues(alpha: 0.85));
    }
  }

  @override
  bool shouldRepaint(covariant _SpineRailPainter old) =>
      old.color != color ||
      old.dashed != dashed ||
      old.hollowNode != hollowNode ||
      old.isFirst != isFirst ||
      old.isLast != isLast;
}

/// Sleek interactive "Your First Go-Through" 3-step onboarding card that turns
/// a user's first 60 seconds in Smriti into an unforgettable guided journey.
class _FirstGoThroughCard extends StatelessWidget {
  final Set<String> doneSteps;
  final VoidCallback onPlayFilm;
  final VoidCallback onOpenAsk;
  final VoidCallback onOpenChecks;
  final VoidCallback onStartTour;
  final VoidCallback onDismiss;

  const _FirstGoThroughCard({
    required this.doneSteps,
    required this.onPlayFilm,
    required this.onOpenAsk,
    required this.onOpenChecks,
    required this.onStartTour,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final doneFilm = doneSteps.contains('film');
    final doneAsk = doneSteps.contains('ask');
    final doneCheck = doneSteps.contains('check');
    final count = (doneFilm ? 1 : 0) + (doneAsk ? 1 : 0) + (doneCheck ? 1 : 0);
    final allDone = count >= 3;
    final accent = allDone ? HelixTokens.evidence : HelixTokens.accent;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HelixTokens.rMd),
        color: accent.withValues(alpha: isDark ? 0.12 : 0.08),
        border: Border.all(color: accent.withValues(alpha: 0.38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                allDone ? Icons.celebration_rounded : Icons.explore_rounded,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  allDone ? 'First Go-Through Complete!' : 'Your First Go-Through · $count/3',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.2, fontWeight: FontWeight.w900, color: cs.onSurface),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(HelixTokens.rPill),
                onTap: onStartTour,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: HelixTokens.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                  ),
                  child: const Text(
                    'Tour',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: HelixTokens.accent),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onDismiss,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.close_rounded, size: 16, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _stepChip(context, 'Day Film', doneFilm, Icons.play_circle_fill_rounded, onPlayFilm),
              const SizedBox(width: 6),
              _stepChip(context, 'Ask AI', doneAsk, Icons.chat_bubble_rounded, onOpenAsk),
              const SizedBox(width: 6),
              _stepChip(context, 'Check', doneCheck, Icons.verified_rounded, onOpenChecks),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepChip(BuildContext context, String label, bool done, IconData icon, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = done ? HelixTokens.evidence : cs.onSurface;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          decoration: BoxDecoration(
            color: done
                ? HelixTokens.evidence.withValues(alpha: isDark ? 0.22 : 0.14)
                : (isDark ? HelixTokens.bgGlass : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: done ? HelixTokens.evidence.withValues(alpha: 0.6) : cs.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                done ? Icons.check_circle_rounded : icon,
                size: 13.5,
                color: done ? HelixTokens.evidence : HelixTokens.accent,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.2, fontWeight: FontWeight.w800, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
