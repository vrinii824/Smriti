/// Step 2 — Spatio-temporal clustering of OBSERVED evidence into events.
///
/// Rule set (deliberately simple and explainable):
///  1. Walk through evidence in time order.
///  2. Start a new event when the time gap to the current event exceeds
///     [EngineConfig.maxGap].
///  3. Split "stays" from "trips": a location fix with speed > 1 m/s is
///     "moving". When moving-state flips, a new event starts.
///  4. During a stay, a new event starts when a geotagged item is farther than
///     [EngineConfig.maxStayDistanceM] from the stay's centroid — UNLESS the very
///     next geotagged item is back near the centroid. Then the far item is a
///     single GPS outlier: it stays in the event but does not move the centroid
///     (the contradiction detector later flags it).
///  5. Items without geo (messages, app activity) simply join by time.
///
/// Calendar items are NOT clustered here: they are plans, not observations.
/// They are attached later (see contradict.dart / attachCalendar).
library;

import 'models.dart';
import 'util.dart';

class _Draft {
  final List<Evidence> items = [];
  bool? moving;
  double sumLat = 0, sumLon = 0;
  int geoCount = 0;
  DateTime end;
  _Draft(Evidence first) : end = first.tEnd;

  GeoPoint? get centroid => geoCount == 0 ? null : GeoPoint(sumLat / geoCount, sumLon / geoCount);

  void add(Evidence e, {bool outlier = false}) {
    items.add(e);
    if (e.tEnd.isAfter(end)) end = e.tEnd;
    if (e.geo != null) {
      moving ??= e.isMoving;
      if (!outlier && !e.isMoving) {
        sumLat += e.geo!.lat;
        sumLon += e.geo!.lon;
        geoCount++;
      }
    }
  }
}

/// Clusters observed (non-calendar) evidence. Input must be time-sorted.
List<Event> clusterObserved(List<Evidence> aligned, EngineConfig cfg) {
  final obs = aligned.where((e) => !e.isPlanned).toList();
  final drafts = <_Draft>[];
  _Draft? cur;

  for (var i = 0; i < obs.length; i++) {
    final e = obs[i];
    if (cur == null) {
      cur = _Draft(e)..add(e);
      continue;
    }
    final gap = e.tStart.difference(cur.end);
    var startNew = gap > cfg.maxGap;
    var outlier = false;

    if (!startNew && e.geo != null) {
      if (cur.moving != null && e.isMoving != cur.moving) {
        startNew = true;
      } else if (!e.isMoving && cur.centroid != null) {
        final d = e.geo!.distanceTo(cur.centroid!);
        if (d > cfg.maxStayDistanceM) {
          final next = _nextGeo(obs, i + 1, e.tEnd, cfg);
          final dtSec = e.tStart.difference(cur.items.last.tStart).inSeconds.abs().clamp(60, 1 << 31);
          final impliedKmh = d / dtSec * 3.6;
          if ((next != null && next.geo!.distanceTo(cur.centroid!) <= cfg.maxStayDistanceM) ||
              e.tStart.isBefore(cur.end) ||
              impliedKmh > cfg.impossibleSpeedKmh) {
            outlier = true; // single far point inside stay or impossible teleport → GPS glitch
          } else {
            startNew = true;
          }
        }
      }
    }

    if (startNew) {
      drafts.add(cur);
      cur = _Draft(e)..add(e);
    } else {
      cur.add(e, outlier: outlier);
    }
  }
  if (cur != null) drafts.add(cur);

  return [
    for (final d in drafts)
      Event(
        id: stableId('ev', d.items.map((e) => e.id)),
        kind: d.moving == true ? EventKind.trip : EventKind.stay,
        evidence: d.items,
        start: d.items.map((e) => e.tStart).reduce((a, b) => a.isBefore(b) ? a : b),
        end: d.end,
        place: d.centroid,
        placeName: _majorityPlace(d.items),
      ),
  ];
}

Evidence? _nextGeo(List<Evidence> obs, int from, DateTime after, EngineConfig cfg) {
  for (var j = from; j < obs.length; j++) {
    if (obs[j].tStart.difference(after) > cfg.maxGap) return null;
    if (obs[j].geo != null && !obs[j].isMoving) return obs[j];
  }
  return null;
}

String? _majorityPlace(List<Evidence> items) {
  final counts = <String, int>{};
  for (final e in items) {
    if (e.placeName != null && !e.isMoving) counts[e.placeName!] = (counts[e.placeName!] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;
  final best = counts.entries.toList()..sort((a, b) => b.value != a.value ? b.value - a.value : a.key.compareTo(b.key));
  return best.first.key;
}
