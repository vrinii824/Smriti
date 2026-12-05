import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../widgets/layer_badge.dart';

/// In-app reproducible benchmark running the exact same `lifecache_core` engine
/// in a background Dart Isolate — numbers match `dart run bin/benchmark.dart --seed N`.
class BenchmarkScreen extends StatefulWidget {
  const BenchmarkScreen({super.key});

  @override
  State<BenchmarkScreen> createState() => _BenchmarkScreenState();
}

class _BenchmarkScreenState extends State<BenchmarkScreen> {
  int _seed = 42;
  bool _includeScale = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<LifeCacheProvider>();
      if (p.benchmarkData == null && !p.benchmarkRunning) {
        p.runBenchmark(seed: _seed);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final data = state.benchmarkData;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Reproducible Benchmark', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const LayerBadge(
              label: 'SYNTHETIC DATA',
              color: HelixTokens.synthetic,
              background: Color(0x26A78BFA),
              icon: Icons.science_rounded,
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Runs lifecache_core live in a Dart Isolate against the Naive 1-Hour Baseline. '
          'Synthetic metrics measure internal consistency under controlled noise, not real-world accuracy.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.35),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Seed:', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    for (final s in [11, 15, 20, 42]) ...[
                      ChoiceChip(
                        label: Text('$s'),
                        selected: _seed == s,
                        onSelected: (_) => setState(() => _seed = s),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _includeScale,
                  onChanged: (v) => setState(() => _includeScale = v ?? false),
                  title: const Text('Include 1k & 10k scalability run (~0.5 s)', style: TextStyle(fontSize: 13)),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: state.benchmarkRunning
                        ? null
                        : () => state.runBenchmark(seed: _seed, includeScale: _includeScale),
                    icon: state.benchmarkRunning
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: HelixTokens.bgVoid),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(state.benchmarkRunning ? 'Running in Isolate...' : 'Run Live Benchmark (Seed $_seed)'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (data != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Seed ${data.seed} (${data.evidenceCount} SYNTHETIC signals)',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 10),
                  _MetricTable(ours: data.ours, base: data.baseline),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Calibration reliability chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Confidence Calibration (10 Bins)', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      Text(
                        'ECE ${data.ours.confidenceEce.toStringAsFixed(3)}',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: HelixTokens.accent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Predicted confidence vs empirical occurrence rate (closer to diagonal = better calibrated).',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 180,
                    child: BarChart(
                      BarChartData(
                        maxY: 1.0,
                        barGroups: [
                          for (var i = 0; i < data.ours.calibrationBins.length; i++)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: data.ours.calibrationBins[i].empiricalAccuracy,
                                  width: 14,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                  color: data.ours.calibrationBins[i].count == 0
                                      ? HelixTokens.bgSurface
                                      : HelixTokens.accent,
                                ),
                              ],
                            ),
                        ],
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 32,
                              getTitlesWidget: (v, _) => Text(v.toStringAsFixed(1), style: const TextStyle(fontSize: 10)),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (v, _) => Text('.${v.toInt()}', style: const TextStyle(fontSize: 10)),
                            ),
                          ),
                        ),
                        gridData: const FlGridData(show: true, drawVerticalLine: false),
                        borderData: FlBorderData(show: false),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (data.scalability.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('On-Device Scalability', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    for (final s in data.scalability)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Text('${s.itemCount} items', style: const TextStyle(fontWeight: FontWeight.w600)),
                            const Spacer(),
                            Text(
                              '${s.elapsedMs.toStringAsFixed(1)} ms  (${s.eventCount} events)',
                              style: const TextStyle(fontFamily: 'monospace', color: HelixTokens.accent),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _MetricTable extends StatelessWidget {
  final MetricRow ours;
  final MetricRow base;
  const _MetricTable({required this.ours, required this.base});

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Clustering ARI ↑', ours.clusteringAri, base.clusteringAri),
      ('Clustering F1 ↑', ours.clusteringF1, base.clusteringF1),
      ('Ordering Kendall τ ↑', ours.orderingTau, base.orderingTau),
      ('Inference Precision ↑', ours.inferencePrecision, base.inferencePrecision),
      ('Inference Recall ↑', ours.inferenceRecall, base.inferenceRecall),
      ('Conflict Precision ↑', ours.contradictionPrecision, base.contradictionPrecision),
      ('Conflict Recall ↑', ours.contradictionRecall, base.contradictionRecall),
      ('Confidence ECE ↓', ours.confidenceEce, base.confidenceEce),
    ];
    return Table(
      columnWidths: const {0: FlexColumnWidth(2.2), 1: FlexColumnWidth(1.1), 2: FlexColumnWidth(1.1)},
      border: TableBorder(horizontalInside: BorderSide(color: Colors.grey.shade200)),
      children: [
        const TableRow(
          children: [
            Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Metric', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
            Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('LifeCache', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: HelixTokens.accent))),
            Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Baseline', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: HelixTokens.textMuted))),
          ],
        ),
        for (final r in rows)
          TableRow(
            children: [
              Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(r.$1, style: const TextStyle(fontSize: 12.5))),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: r.$2),
                  duration: HelixTokens.motionSlow,
                  curve: HelixTokens.easeOut,
                  builder: (_, val, _) => Text(
                    val.toStringAsFixed(3),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontFamily: 'monospace', fontSize: 12.5, color: HelixTokens.evidenceGlow),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(r.$3.toStringAsFixed(3), textAlign: TextAlign.right, style: const TextStyle(color: HelixTokens.textMuted, fontFamily: 'monospace', fontSize: 12.5)),
              ),
            ],
          ),
      ],
    );
  }
}
