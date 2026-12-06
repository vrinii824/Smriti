/// Step 3 — Calendar attachment and contradiction handling.
///
/// Resolution policy (documented, applied in this order of trust):
///     USER OVERRIDE  >  OBSERVED (photo / GPS fix)  >  CLAIMED (message)  >  PLANNED (calendar)
///
/// Detectors:
///  * cancelled           — a message with a cancel word ("cancel", "skip", "not going", ...)
///                          that shares a keyword with a calendar entry, sent before it.
///  * timeShift           — a calendar entry whose time window contains no matching
///                          evidence, while a matching (keyword/place) event exists within
///                          ±[EngineConfig.timeShiftSearch].
///  * impossibleLocation  — two consecutive geotagged items whose implied speed exceeds
///                          [EngineConfig.impossibleSpeedKmh] ("two places at once").
///
/// Every conflict gets a deterministic id so a user override survives re-runs.
library;

import 'dart:math' as math;

import 'models.dart';
import 'util.dart';

const _cancelWords = [
  'cancel',
  'cancelled',
  'canceled',
  'skip',
  'skipping',
  'not going',
  'called off',
  'won\'t make it',
  'nahi ja',
  'nahi gaya',
  'chhod diya',
];

bool _isCancelText(String lower) {
  if (lower.contains('don\'t cancel') || lower.contains('dont cancel') || lower.contains('not cancelled')) {
    return false;
  }
  return _cancelWords.any((w) => RegExp(r'(?:^|\b)' + RegExp.escape(w) + r'(?:\b|$)').hasMatch(lower));
}

String _friendlySignalType(SourceType t) => switch (t) {
      SourceType.photo => 'camera photo',
      SourceType.screenshot => 'screenshot',
      SourceType.calendar => 'calendar plan',
      SourceType.message => 'message',
      SourceType.appActivity => 'app session',
      SourceType.location => 'location pin',
      SourceType.voiceNote => 'voice note',
      SourceType.document => 'document',
    };

class ContradictionOutput {
  final List<Event> events;
  final List<Conflict> conflicts;
  const ContradictionOutput(this.events, this.conflicts);
}

Set<String> _tokensOfEvidence(Evidence e) => {...tokenize(e.text), ...tokenize(e.placeName ?? '')};

/// 2 points for a place-name match, +1 per shared keyword in the evidence text.
int _matchScore(Event ev, Evidence cal, Set<String> calTokens) {
  var s = 0;
  if (cal.placeName != null && ev.placeName != null) {
    final a = tokenize(cal.placeName!).toSet(), b = tokenize(ev.placeName!).toSet();
    final inter = a.intersection(b).length;
    if (inter > 0 && inter >= math.min(a.length, b.length)) s += 2; // one name contains the other
  }
  final textTokens = {for (final e in ev.observed) ...tokenize(e.text)};
  s += textTokens.intersection(tokenize(cal.text).toSet()).length;
  return s;
}

Duration _overlap(DateTime a0, DateTime a1, DateTime b0, DateTime b1) {
  final s = a0.isAfter(b0) ? a0 : b0;
  final e = a1.isBefore(b1) ? a1 : b1;
  return e.isAfter(s) ? e.difference(s) : Duration.zero;
}

ContradictionOutput attachCalendarAndDetect(
  List<Evidence> aligned,
  List<Event> observedEvents,
  EngineConfig cfg, {
  Set<String> overrides = const {},
}) {
  final events = [...observedEvents];
  final stayEvents = events.where((ev) => ev.kind == EventKind.stay).toList();
  final conflicts = <Conflict>[];
  final calendar = aligned.where((e) => e.isPlanned).toList();
  final messages = aligned.where((e) => e.type == SourceType.message).toList();

  for (final cal in calendar) {
    final calTokens = _tokensOfEvidence(cal);

    // --- Check overlapping observed stays first (Observed > Claimed > Planned) ---
    final winStart = cal.tStart.subtract(cfg.calendarAttachTolerance);
    final winEnd = cal.tEnd.add(cfg.calendarAttachTolerance);
    final searchStart = cal.tStart.subtract(cfg.timeShiftSearch);
    final searchEnd = cal.tEnd.add(cfg.timeShiftSearch);
    final nearbyStays = <Event>[];
    final evFrom = _lowerBound(stayEvents, searchStart.subtract(const Duration(hours: 4)), (ev) => ev.start);
    for (var ei = evFrom; ei < stayEvents.length; ei++) {
      final ev = stayEvents[ei];
      if (ev.start.isAfter(searchEnd)) break;
      if (ev.end.isAfter(searchStart)) nearbyStays.add(ev);
    }

    final overlapping = nearbyStays
        .where((ev) => _overlap(ev.start, ev.end, winStart, winEnd) > Duration.zero)
        .toList()
      ..sort((a, b) => _overlap(b.start, b.end, winStart, winEnd).compareTo(_overlap(a.start, a.end, winStart, winEnd)));

    final matchingOverlap = overlapping.where((ev) {
      if (cal.placeName != null &&
          ev.placeName != null &&
          tokenize(cal.placeName!).toSet().intersection(tokenize(ev.placeName!).toSet()).isEmpty) {
        return false; // physically at a different place -> not attending this calendar event
      }
      return _matchScore(ev, cal, calTokens) > 0;
    }).toList();
    if (matchingOverlap.isNotEmpty) {
      matchingOverlap.first.evidence.add(cal);
      continue;
    }

    // --- Detector 1: cancellation message (binary-searched 18h window) ----
    Evidence? cancelMsg;
    final msgFrom = _lowerBound(messages, cal.tStart.subtract(const Duration(hours: 18)), (m) => m.tStart);
    for (var mi = msgFrom; mi < messages.length; mi++) {
      final m = messages[mi];
      if (m.tStart.isAfter(cal.tEnd)) break;
      final lower = m.text.toLowerCase();
      if (_isCancelText(lower) && tokenize(m.text).toSet().intersection(calTokens).isNotEmpty) {
        cancelMsg = m;
        break;
      }
    }
    if (cancelMsg != null) {
      final id = stableId('cf', ['cancelled', cal.id, cancelMsg.id]);
      final overridden = overrides.contains(id);
      final ev = Event(
        id: stableId('ev', [cal.id]),
        kind: EventKind.plannedOnly,
        evidence: [cal],
        start: cal.tStart,
        end: cal.tEnd,
        placeName: cal.placeName,
        cancelled: !overridden,
      );
      events.add(ev);
      conflicts.add(Conflict(
        id: id,
        kind: ConflictKind.cancelled,
        evidenceIds: [cal.id, cancelMsg.id],
        description: 'Calendar planned "${cal.text}", but your message said "${cancelMsg.text}".',
        policyApplied: 'Message beats outdated calendar plan.',
        resolution: overridden
            ? 'You confirmed it happened anyway.'
            : 'Marked as skipped — kept struck-through so your timeline stays honest.',
        userOverride: overridden ? 'It happened anyway' : null,
      ));
      continue;
    }

    // --- Detector 2: time shift -------------------------------------------
    // Best keyword/place match within the search window (place match counts double).
    Event? shifted;
    var bestScore = 0;
    var bestDist = const Duration(days: 9999);
    for (final ev in nearbyStays) {
      final score = _matchScore(ev, cal, calTokens);
      if (score == 0) continue;
      final dist = (ev.start.difference(cal.tStart)).abs();
      if (dist > cfg.timeShiftSearch) continue;
      if (score > bestScore || (score == bestScore && dist < bestDist)) {
        bestScore = score;
        bestDist = dist;
        shifted = ev;
      }
    }
    if (shifted != null) {
      final anchor = shifted.observed.first;
      final id = stableId('cf', ['timeShift', cal.id, shifted.id]);
      final overridden = overrides.contains(id);
      final calLocal = cal.tStart.add(cfg.utcOffset);
      final obsLocal = shifted.start.add(cfg.utcOffset);
      if (overridden) {
        events.add(Event(
          id: stableId('ev', [cal.id]),
          kind: EventKind.plannedOnly,
          evidence: [cal],
          start: cal.tStart,
          end: cal.tEnd,
          placeName: cal.placeName,
        ));
      } else {
        shifted.evidence.add(cal);
      }
      conflicts.add(Conflict(
        id: id,
        kind: ConflictKind.timeShift,
        evidenceIds: [cal.id, anchor.id],
        description: 'Calendar says "${cal.text}" at ${hhmm(calLocal)}, but matching evidence '
            '(${shifted.placeName ?? 'same keywords'}) is at ${hhmm(obsLocal)}.',
        policyApplied: 'Observed (photos, location) beats planned (calendar).',
        resolution: overridden
            ? 'You chose the calendar time; kept as a separate planned entry.'
            : 'Placed at the observed time ${hhmm(obsLocal)}; calendar time treated as outdated.',
        userOverride: overridden ? 'Trust calendar time' : null,
      ));
      continue;
    }

    // --- No keyword match anywhere: trust time overlap (unless both sides name
    //     different places), else keep it as a planned-only entry. ---
    final placeClash = overlapping.isNotEmpty &&
        cal.placeName != null &&
        overlapping.first.placeName != null &&
        tokenize(cal.placeName!).toSet().intersection(tokenize(overlapping.first.placeName!).toSet()).isEmpty;
    if (overlapping.isNotEmpty && !placeClash) {
      overlapping.first.evidence.add(cal);
    } else {
      events.add(Event(
        id: stableId('ev', [cal.id]),
        kind: EventKind.plannedOnly,
        evidence: [cal],
        start: cal.tStart,
        end: cal.tEnd,
        placeName: cal.placeName,
      ));
    }
  }

  // --- Detector 3: impossible location (two places at once) ----------------
  final evOf = <String, Event>{for (final ev in events) for (final e in ev.evidence) e.id: ev};
  final geo = aligned.where((e) => e.geo != null && !e.isPlanned).toList();
  final flagged = <String>{};
  for (var i = 0; i + 1 < geo.length; i++) {
    final p = geo[i], q = geo[i + 1];
    final dtSec = q.tStart.difference(p.tStart).inSeconds.abs().clamp(60, 1 << 31);
    final kmh = p.geo!.distanceTo(q.geo!) / dtSec * 3.6;
    if (kmh <= cfg.impossibleSpeedKmh) continue;
    // Blame the item that is farther from its own event's centroid; tie-break by
    // missing placeName, fewer corroborating signals, and non-GPS photo tag.
    double off(Evidence e) {
      final c = evOf[e.id]?.place;
      return c == null ? 0 : e.geo!.distanceTo(c);
    }

    final offP = off(p), offQ = off(q);
    final Evidence culprit;
    if ((offP - offQ).abs() > 1.0) {
      culprit = offP > offQ ? p : q;
    } else if (p.placeName == null && q.placeName != null) {
      culprit = p;
    } else if (q.placeName == null && p.placeName != null) {
      culprit = q;
    } else if (p.type != SourceType.location && q.type == SourceType.location) {
      culprit = p;
    } else if (q.type != SourceType.location && p.type == SourceType.location) {
      culprit = q;
    } else {
      final cntP = evOf[p.id]?.evidence.length ?? 0;
      final cntQ = evOf[q.id]?.evidence.length ?? 0;
      culprit = cntQ <= cntP ? q : p;
    }
    if (!flagged.add(culprit.id)) continue;
    final other = identical(culprit, p) ? q : p;
    final distKm = (p.geo!.distanceTo(q.geo!) / 1000.0).round();
    final dtMin = math.max(1, (dtSec / 60.0).round());
    final nearPlace = other.placeName ?? evOf[other.id]?.placeName ?? 'your verified stay';
    final id = stableId('cf', ['impossibleLocation', culprit.id]);
    final overridden = overrides.contains(id);
    if (overridden) {
      // User confirmed the remote GPS tag is genuine: split it out of the absorbed stay!
      final hostEv = evOf[culprit.id];
      if (hostEv != null && hostEv.evidence.length > 1) {
        hostEv.evidence.removeWhere((e) => e.id == culprit.id);
        final splitEv = Event(
          id: stableId('ev', ['override-loc', culprit.id]),
          kind: EventKind.stay,
          start: culprit.tStart,
          end: culprit.tEnd,
          place: culprit.geo,
          placeName: culprit.placeName ?? 'Confirmed Remote Spot',
          evidence: [culprit],
        );
        events.add(splitEv);
        evOf[culprit.id] = splitEv;
      }
    }
    conflicts.add(Conflict(
      id: id,
      kind: ConflictKind.impossibleLocation,
      evidenceIds: [culprit.id, other.id],
      description: 'A ${_friendlySignalType(culprit.type)} GPS tag jumped ~$distKm km away from $nearPlace in $dtMin min (${kmh.round()} km/h) — physically impossible.',
      policyApplied: 'Nearby verified stay beats an isolated GPS jump.',
      resolution: overridden
          ? 'You confirmed this location tag is genuine.'
          : 'Ignored the glitched GPS tag while keeping your moment intact by time.',
      userOverride: overridden ? 'Location is genuine' : null,
    ));
  }

  events.sort((a, b) => a.start.compareTo(b.start));
  return ContradictionOutput(events, conflicts);
}

int _lowerBound<T>(List<T> sorted, DateTime target, DateTime Function(T) key) {
  var lo = 0, hi = sorted.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (key(sorted[mid]).isBefore(target)) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}
