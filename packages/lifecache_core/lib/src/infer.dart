/// Step 5 — Missing-event inference (the INFERRED layer).
///
/// Inferred events are produced from GAPS and PATTERNS between evidence-backed
/// events. They are returned in a separate list, never added to an Event's
/// evidence, their confidence is capped (default 0.6), and each carries a
/// plain-English rationale.
///
///  * travel  — event A at place X ends, event B at place Y starts, X and Y are
///              > 500 m apart, nothing explains the gap → you must have travelled.
///  * routine — you were at place P around the same time on most days; on a day
///              with an unexplained gap at that time, a usual visit is inferred.
library;

import 'dart:math' as math;

import 'models.dart';
import 'util.dart';

List<InferredEvent> inferMissing(List<Event> events, EngineConfig cfg) {
  final real = events.where((e) => e.kind != EventKind.plannedOnly).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  return [..._inferTravel(real, cfg), ..._inferRoutine(real, cfg)];
}

List<InferredEvent> _inferTravel(List<Event> real, EngineConfig cfg) {
  final out = <InferredEvent>[];
  for (var i = 0; i + 1 < real.length; i++) {
    final a = real[i], b = real[i + 1];
    if (a.kind != EventKind.stay || b.kind != EventKind.stay) continue;
    if (a.place == null || b.place == null) continue;
    final gap = b.start.difference(a.end);
    if (gap < cfg.minUnexplainedGap || gap > const Duration(hours: 4)) continue;
    final d = a.place!.distanceTo(b.place!);
    if (d < cfg.minTravelDistanceM) continue;
    final kmh = d / gap.inSeconds * 3.6;
    if (kmh > cfg.impossibleSpeedKmh) continue; // that's a contradiction, not travel
    // Reject implausibly slow multi-hour gaps (e.g. 2 km over 3+ hours is an unlogged afternoon, not continuous walking)
    if (kmh < 2.0 && gap > const Duration(minutes: 90)) continue;
    final plausibility = (kmh <= 60 ? 1.0 : 0.6) * (gap <= const Duration(minutes: 90) ? 1.0 : 0.7);
    final from = a.placeName ?? 'previous place';
    final to = b.placeName ?? 'next place';
    out.add(InferredEvent(
      id: stableId('inf', ['travel', a.id, b.id]),
      kind: InferenceKind.travel,
      start: a.end,
      end: b.start,
      title: 'Travel: $from → $to',
      rationale: 'You were at $from until ${hhmm(a.end.add(cfg.utcOffset))} and at $to from '
          '${hhmm(b.start.add(cfg.utcOffset))} (${(d / 1000).toStringAsFixed(1)} km apart). '
          'No evidence covers the ${gap.inMinutes} min in between, so travel is inferred '
          '(~${kmh.round()} km/h, plausible).',
      confidence: cfg.inferredConfidenceCap * plausibility,
      basedOnEventIds: [a.id, b.id],
    ));
  }
  return out;
}

List<InferredEvent> _inferRoutine(List<Event> real, EngineConfig cfg) {
  if (real.isEmpty) return const [];
  DateTime dayOf(DateTime t) {
    final l = t.add(cfg.utcOffset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  int minuteOfDay(DateTime t) {
    final l = t.add(cfg.utcOffset);
    return l.hour * 60 + l.minute;
  }

  final byDay = <DateTime, List<Event>>{};
  for (final e in real) {
    byDay.putIfAbsent(dayOf(e.start), () => []).add(e);
  }
  final days = byDay.keys.toList()..sort();
  if (days.length < 3) return const [];

  // place -> day -> first visit (start minute, duration)
  final visits = <String, Map<DateTime, List<int>>>{};
  for (final e in real.where((e) => e.kind == EventKind.stay && e.placeName != null)) {
    final m = visits.putIfAbsent(e.placeName!, () => {});
    m.putIfAbsent(dayOf(e.start), () => [minuteOfDay(e.start), e.end.difference(e.start).inMinutes]);
  }

  final out = <InferredEvent>[];
  final needed = math.max(2, (0.6 * days.length).ceil());
  for (final entry in visits.entries) {
    final perDay = entry.value;
    if (perDay.length < needed || perDay.length == days.length) continue;
    final starts = perDay.values.map((v) => v[0]).toList()..sort();
    final durs = perDay.values.map((v) => v[1]).toList()..sort();
    if (starts.last - starts.first > 90) continue; // not a consistent time of day
    final medStart = starts[starts.length ~/ 2];
    final medDur = math.max(15, durs[durs.length ~/ 2]);

    for (final day in days) {
      if (perDay.containsKey(day)) continue;
      final ws = day.add(Duration(minutes: medStart)).subtract(cfg.utcOffset);
      final we = ws.add(Duration(minutes: medDur));
      final dayEvents = byDay[day] ?? const <Event>[];
      final busy = dayEvents.any((e) => e.start.isBefore(we) && e.end.isAfter(ws));
      if (busy) continue;
      final ratio = perDay.length / days.length;
      out.add(InferredEvent(
        id: stableId('inf', ['routine', entry.key, day.toIso8601String()]),
        kind: InferenceKind.routine,
        start: ws,
        end: we,
        title: 'Usual visit: ${entry.key}',
        rationale: 'You were at ${entry.key} around ${_fmtMin(medStart)} on ${perDay.length} of '
            '${days.length} days. On this day ${_fmtMin(medStart)}–${_fmtMin(medStart + medDur)} has no '
            'evidence at all, so your usual visit is inferred.',
        confidence: cfg.inferredConfidenceCap * ratio,
        basedOnEventIds: [],
      ));
    }
  }
  return out;
}

String _fmtMin(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
