/// Reproducible benchmark metrics, naive baseline, noise sweep, and scalability.
///
/// Important methodological note (also stated in README and deck):
///  * Synthetic-data metrics measure internal consistency and algorithmic
///    behaviour under controlled noise, NOT real-world accuracy.
///  * Inference recall is computed ONLY over inferable dropped ground-truth
///    events (travel gaps >500m and recurring routine gaps), not arbitrary drops.
///  * Confidence combination assumes independent source types (known limitation).
library;

import 'dart:math' as math;

import 'engine.dart';
import 'models.dart';
import 'synth.dart';

class MetricRow {
  final double clusteringAri;
  final double clusteringF1;
  final double orderingTau;
  final double inferencePrecision;
  final double inferenceRecall;
  final double contradictionPrecision;
  final double contradictionRecall;
  final double confidenceEce;
  final List<CalibrationBin> calibrationBins;

  const MetricRow({
    required this.clusteringAri,
    required this.clusteringF1,
    required this.orderingTau,
    required this.inferencePrecision,
    required this.inferenceRecall,
    required this.contradictionPrecision,
    required this.contradictionRecall,
    required this.confidenceEce,
    required this.calibrationBins,
  });

  Map<String, dynamic> toJson() => {
        'clusteringAri': _r(clusteringAri),
        'clusteringF1': _r(clusteringF1),
        'orderingTau': _r(orderingTau),
        'inferencePrecision': _r(inferencePrecision),
        'inferenceRecall': _r(inferenceRecall),
        'contradictionPrecision': _r(contradictionPrecision),
        'contradictionRecall': _r(contradictionRecall),
        'confidenceEce': _r(confidenceEce),
      };
}

class CalibrationBin {
  final double low;
  final double high;
  final int count;
  final double meanConfidence;
  final double empiricalAccuracy;
  const CalibrationBin(this.low, this.high, this.count, this.meanConfidence, this.empiricalAccuracy);
}

class MetricSummary {
  final String label;
  final int nSeeds;
  final Map<String, double> mean;
  final Map<String, double> std;
  final List<CalibrationBin> pooledBins;

  const MetricSummary(this.label, this.nSeeds, this.mean, this.std, this.pooledBins);

  Map<String, dynamic> toJson() => {
        'label': label,
        'nSeeds': nSeeds,
        'mean': {for (final e in mean.entries) e.key: _r(e.value)},
        'std': {for (final e in std.entries) e.key: _r(e.value)},
      };
}

class ScalabilityPoint {
  final int itemCount;
  final double elapsedMs;
  final int eventCount;
  final int inferredCount;
  const ScalabilityPoint(this.itemCount, this.elapsedMs, this.eventCount, this.inferredCount);

  Map<String, dynamic> toJson() => {
        'itemCount': itemCount,
        'elapsedMs': _r(elapsedMs),
        'eventCount': eventCount,
        'inferredCount': inferredCount,
      };
}

/// Evaluate [LifeCacheEngine] on one synthetic dataset.
MetricRow evaluateEngine(SyntheticDataset ds, {EngineConfig cfg = const EngineConfig()}) {
  final res = LifeCacheEngine(cfg).run(ds.evidence);
  return _scorePrediction(
    ds: ds,
    events: res.events,
    inferred: res.inferred,
    conflicts: res.conflicts,
  );
}

/// Naive baseline:
///  * Fixed 1-hour time buckets on RAW timestamps (no EXIF skew fix)
///  * No missing-event inference (recall = 0)
///  * No contradiction detection (recall = 0)
///  * Uniform 0.5 confidence on every bucket
MetricRow evaluateBaseline(SyntheticDataset ds) {
  final buckets = <int, List<Evidence>>{};
  for (final e in ds.evidence) {
    final hourKey = e.tStart.millisecondsSinceEpoch ~/ 3600000;
    buckets.putIfAbsent(hourKey, () => []).add(e);
  }
  final keys = buckets.keys.toList()..sort();
  final events = <Event>[];
  for (final k in keys) {
    final items = buckets[k]!;
    items.sort((a, b) => a.tStart.compareTo(b.tStart));
    events.add(Event(
      id: 'base-$k',
      kind: EventKind.stay,
      evidence: items,
      start: items.first.tStart,
      end: items.map((e) => e.tEnd).reduce((a, b) => a.isAfter(b) ? a : b),
      confidence: 0.5,
    ));
  }
  return _scorePrediction(ds: ds, events: events, inferred: const [], conflicts: const []);
}

MetricRow _scorePrediction({
  required SyntheticDataset ds,
  required List<Event> events,
  required List<InferredEvent> inferred,
  required List<Conflict> conflicts,
}) {
  // 1. Clustering ARI & Pairwise F1 over non-noise evidence items.
  final predCluster = <String, String>{};
  for (final ev in events) {
    for (final e in ev.evidence) {
      predCluster[e.id] = ev.id;
    }
  }
  final ids = ds.evidence.where((e) => ds.label[e.id] != null && predCluster.containsKey(e.id)).map((e) => e.id).toList();
  final gtLabels = [for (final id in ids) ds.label[id]!];
  final prLabels = [for (final id in ids) predCluster[id]!];
  final pairStats = _pairwiseStats(gtLabels, prLabels);

  // 2. Ordering Kendall tau over ground-truth events matched to predicted events.
  final gtById = {for (final g in ds.gtEvents) g.id: g};
  final matchedOrder = <(DateTime, DateTime)>[];
  for (final ev in events) {
    final counts = <String, int>{};
    for (final e in ev.evidence) {
      final gid = ds.label[e.id];
      if (gid != null) counts[gid] = (counts[gid] ?? 0) + 1;
    }
    if (counts.isEmpty) continue;
    final topGtId = (counts.entries.toList()..sort((a, b) => b.value - a.value)).first.key;
    final gtEv = gtById[topGtId];
    if (gtEv != null && !gtEv.dropped) {
      matchedOrder.add((gtEv.start, ev.start));
    }
  }
  final tau = _kendallTau(matchedOrder);

  // 3. Inference precision & recall (ONLY over inferable dropped GT events).
  final inferableTargets = ds.gtEvents.where((g) => g.dropped && g.inferable).toList();
  final matchedTargets = <int>{};
  var infTp = 0;
  for (final inf in inferred) {
    for (var i = 0; i < inferableTargets.length; i++) {
      if (matchedTargets.contains(i)) continue;
      if (_overlapRatio(inf.start, inf.end, inferableTargets[i].start, inferableTargets[i].end) >= 0.5) {
        matchedTargets.add(i);
        infTp++;
        break;
      }
    }
  }
  final infPrec = inferred.isEmpty ? (inferableTargets.isEmpty ? 1.0 : 0.0) : infTp / inferred.length;
  final infRec = inferableTargets.isEmpty ? 1.0 : infTp / inferableTargets.length;

  // 4. Contradiction precision & recall.
  final matchedGtC = <int>{};
  var conTp = 0;
  for (final c in conflicts) {
    final cSet = c.evidenceIds.toSet();
    for (var i = 0; i < ds.contradictions.length; i++) {
      if (matchedGtC.contains(i)) continue;
      final g = ds.contradictions[i];
      if (g.kind == c.kind && g.evidenceIds.any(cSet.contains)) {
        matchedGtC.add(i);
        conTp++;
        break;
      }
    }
  }
  final conPrec = conflicts.isEmpty ? (ds.contradictions.isEmpty ? 1.0 : 0.0) : conTp / conflicts.length;
  final conRec = ds.contradictions.isEmpty ? 1.0 : conTp / ds.contradictions.length;

  // 5. Confidence ECE (10 bins): did the event actually occur?
  final confPairs = <(double, bool)>[];
  for (final ev in events) {
    final counts = <String, int>{};
    for (final e in ev.evidence) {
      final gid = ds.label[e.id];
      if (gid != null) counts[gid] = (counts[gid] ?? 0) + 1;
    }
    if (counts.isEmpty) {
      // Pure noise cluster: did not correspond to a real event.
      confPairs.add((ev.confidence, false));
    } else {
      final topGtId = (counts.entries.toList()..sort((a, b) => b.value - a.value)).first.key;
      final gtEv = gtById[topGtId]!;
      confPairs.add((ev.confidence, gtEv.occurred));
    }
  }
  final cal = _computeEce(confPairs, bins: 10);

  return MetricRow(
    clusteringAri: pairStats.$1,
    clusteringF1: pairStats.$2,
    orderingTau: tau,
    inferencePrecision: infPrec,
    inferenceRecall: infRec,
    contradictionPrecision: conPrec,
    contradictionRecall: conRec,
    confidenceEce: cal.$1,
    calibrationBins: cal.$2,
  );
}

/// Summarize a list of [MetricRow]s into mean ± std and pooled calibration bins.
MetricSummary summarizeMetrics(String label, List<MetricRow> rows) {
  final keys = [
    'clusteringAri',
    'clusteringF1',
    'orderingTau',
    'inferencePrecision',
    'inferenceRecall',
    'contradictionPrecision',
    'contradictionRecall',
    'confidenceEce',
  ];
  double getVal(MetricRow r, String k) => switch (k) {
        'clusteringAri' => r.clusteringAri,
        'clusteringF1' => r.clusteringF1,
        'orderingTau' => r.orderingTau,
        'inferencePrecision' => r.inferencePrecision,
        'inferenceRecall' => r.inferenceRecall,
        'contradictionPrecision' => r.contradictionPrecision,
        'contradictionRecall' => r.contradictionRecall,
        'confidenceEce' => r.confidenceEce,
        _ => 0,
      };
  final mean = <String, double>{};
  final std = <String, double>{};
  for (final k in keys) {
    final vals = [for (final r in rows) getVal(r, k)];
    final m = vals.reduce((a, b) => a + b) / vals.length;
    final v = vals.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / vals.length;
    mean[k] = m;
    std[k] = math.sqrt(v);
  }
  // Pool calibration bins across seeds.
  final pooled = <CalibrationBin>[];
  for (var b = 0; b < 10; b++) {
    var cnt = 0;
    var sumConf = 0.0;
    var sumAcc = 0.0;
    for (final r in rows) {
      final bin = r.calibrationBins[b];
      cnt += bin.count;
      sumConf += bin.meanConfidence * bin.count;
      sumAcc += bin.empiricalAccuracy * bin.count;
    }
    pooled.add(CalibrationBin(b / 10.0, (b + 1) / 10.0, cnt, cnt == 0 ? 0 : sumConf / cnt, cnt == 0 ? 0 : sumAcc / cnt));
  }
  return MetricSummary(label, rows.length, mean, std, pooled);
}

/// Run scalability benchmark on [counts] evidence items (e.g. 1k, 10k, 100k).
/// Synthesizes a multi-week stream by tiling shifted personas so every item is
/// realistic and time-ordered without artificial shortcuts.
List<ScalabilityPoint> runScalabilityBenchmark({
  List<int> counts = const [1000, 10000, 100000],
  EngineConfig cfg = const EngineConfig(),
}) {
  final engine = LifeCacheEngine(cfg);
  final out = <ScalabilityPoint>[];
  for (final target in counts) {
    final items = <Evidence>[];
    var batch = 0;
    while (items.length < target) {
      final ds = generatePersona(100 + batch, noise: NoiseLevel.medium);
      final dayShift = Duration(days: batch * 6);
      for (final e in ds.evidence) {
        if (items.length >= target) break;
        items.add(Evidence(
          id: 'sc-$batch-${e.id}',
          type: e.type,
          tStart: e.tStart.add(dayShift),
          tEnd: e.tEnd.add(dayShift),
          tUncertainty: e.tUncertainty,
          geo: e.geo,
          speedMps: e.speedMps,
          placeName: e.placeName,
          text: e.text,
          source: e.source,
          provenance: e.provenance,
          synthetic: true,
        ));
      }
      batch++;
    }
    final sw = Stopwatch()..start();
    final res = engine.run(items);
    sw.stop();
    out.add(ScalabilityPoint(items.length, sw.elapsedMicroseconds / 1000.0, res.events.length, res.inferred.length));
  }
  return out;
}

/// Pairwise ARI and Pairwise F1 via contingency table — O(n + k1*k2), fast even at scale.
(double, double) _pairwiseStats(List<String> gt, List<String> pr) {
  final n = gt.length;
  if (n < 2) return (1.0, 1.0);
  final aCounts = <String, int>{};
  final bCounts = <String, int>{};
  final abCounts = <String, int>{};
  for (var i = 0; i < n; i++) {
    aCounts[gt[i]] = (aCounts[gt[i]] ?? 0) + 1;
    bCounts[pr[i]] = (bCounts[pr[i]] ?? 0) + 1;
    final key = '${gt[i]}\x00${pr[i]}';
    abCounts[key] = (abCounts[key] ?? 0) + 1;
  }
  double c2(int k) => k < 2 ? 0.0 : k * (k - 1) / 2.0;
  final sumAb = abCounts.values.fold(0.0, (s, v) => s + c2(v));
  final sumA = aCounts.values.fold(0.0, (s, v) => s + c2(v));
  final sumB = bCounts.values.fold(0.0, (s, v) => s + c2(v));
  final total = c2(n);
  final expected = total == 0 ? 0.0 : (sumA * sumB) / total;
  final maxIdx = 0.5 * (sumA + sumB);
  final ari = (maxIdx - expected).abs() < 1e-12 ? 1.0 : (sumAb - expected) / (maxIdx - expected);
  final prec = sumB == 0 ? 1.0 : sumAb / sumB;
  final rec = sumA == 0 ? 1.0 : sumAb / sumA;
  final f1 = (prec + rec) == 0 ? 0.0 : 2 * prec * rec / (prec + rec);
  return (ari.clamp(-1.0, 1.0), f1.clamp(0.0, 1.0));
}

double _kendallTau(List<(DateTime, DateTime)> pairs) {
  final n = pairs.length;
  if (n < 2) return 1.0;
  var conc = 0, disc = 0;
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final dg = pairs[i].$1.compareTo(pairs[j].$1);
      final dp = pairs[i].$2.compareTo(pairs[j].$2);
      if (dg == 0 || dp == 0) continue;
      if (dg * dp > 0) {
        conc++;
      } else {
        disc++;
      }
    }
  }
  final denom = conc + disc;
  return denom == 0 ? 1.0 : (conc - disc) / denom;
}

double _overlapRatio(DateTime a0, DateTime a1, DateTime b0, DateTime b1) {
  final s = a0.isAfter(b0) ? a0 : b0;
  final e = a1.isBefore(b1) ? a1 : b1;
  if (!e.isAfter(s)) return 0.0;
  final inter = e.difference(s).inSeconds;
  final target = b1.difference(b0).inSeconds;
  return target <= 0 ? 0.0 : inter / target;
}

(double, List<CalibrationBin>) _computeEce(List<(double, bool)> pairs, {int bins = 10}) {
  final out = <CalibrationBin>[];
  var ece = 0.0;
  final n = pairs.length;
  for (var b = 0; b < bins; b++) {
    final lo = b / bins, hi = (b + 1) / bins;
    final inBin = pairs.where((p) => p.$1 >= lo && (b == bins - 1 ? p.$1 <= hi : p.$1 < hi)).toList();
    if (inBin.isEmpty) {
      out.add(CalibrationBin(lo, hi, 0, 0, 0));
      continue;
    }
    final meanC = inBin.map((p) => p.$1).reduce((a, b) => a + b) / inBin.length;
    final acc = inBin.where((p) => p.$2).length / inBin.length;
    ece += (inBin.length / n) * (meanC - acc).abs();
    out.add(CalibrationBin(lo, hi, inBin.length, meanC, acc));
  }
  return (ece, out);
}

double _r(double v) => double.parse(v.toStringAsFixed(4));
