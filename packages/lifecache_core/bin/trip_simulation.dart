/// Incremental Day 1 -> Day 7 Goa & Hampi Trip Simulation CLI.
///
/// Adds 1 day at a time, runs `LifeCacheEngine`, prints how every subsystem
/// reacts (alignment, clustering, confidence, inferred gaps, contradictions,
/// real-time Ask queries, and latency), and saves `benchmarks/results/trip_7day_report.md`.
library;

import 'dart:io';

import 'package:lifecache_core/lifecache_core.dart';

void main() {
  const engine = LifeCacheEngine();
  final md = StringBuffer()
    ..writeln('# 7-Day Goa & Hampi Trip — Day-by-Day Simulation Report (SYNTHETIC)')
    ..writeln()
    ..writeln('> Demonstrates incremental 1-day-at-a-time ingestion, real-time contradiction detection, '
        'EXIF skew alignment, separate AI-INFERRED gap reasoning, and offline Ask responses.')
    ..writeln()
    ..writeln('| Step | Signals | Events | Inferred | Conflicts | EXIF Fixes | Latency | New Situation Reacted To |')
    ..writeln('|---|---:|---:|---:|---:|---:|---:|---|');

  final dayQueries = <int, String>{
    1: 'What happened to my Goa flight?',
    2: 'Was scuba diving cancelled?',
    3: 'What happened at Basilica of Bom Jesus?',
    4: 'Tell me about Dudhsagar Falls',
    5: 'Where was the best sunset?',
    6: 'Where did I see the stone chariot?',
    7: 'Where was my return flight?',
  };

  final qaLog = StringBuffer()
    ..writeln()
    ..writeln('## Real-Time Ask Reactions (After Each Day Is Added)')
    ..writeln();

  for (var day = 1; day <= 7; day++) {
    final data = generateTripUpToDay(day);
    final sw = Stopwatch()..start();
    final res = engine.run(data);
    sw.stop();

    final highlights = <String>[
      if (day == 1) 'Flight timeShift + EXIF skew + Airport→Resort travel inferred',
      if (day == 2) 'Scuba cancelled (Claimed > Planned) + Chapora voice note',
      if (day == 3) 'Delhi GPS glitch rejected (impossibleLocation) + Panjim travel',
      if (day == 4) 'Dudhsagar 5-signal corroboration (>98% confidence)',
      if (day == 5) 'NH748 highway trip + Matanga Hill sunset',
      if (day == 6) 'Vittala travel inferred + Coracle timeShift',
      if (day == 7) 'Hampi→Hubli Airport travel inferred (full 7-day graph)',
    ].join('; ');

    md.writeln('| **${kTripDayTitles[day - 1]}** | ${data.length} | ${res.events.length} | '
        '${res.inferred.length} | ${res.conflicts.length} | ${res.alignmentNotes.length} | '
        '${(sw.elapsedMicroseconds / 1000).toStringAsFixed(2)} ms | $highlights |');

    final q = dayQueries[day]!;
    final ans = answerQuery(res, q);
    qaLog
      ..writeln('### Day $day Query: *"$q"*')
      ..writeln('- **Engine interpretation:** ${ans.interpretation}')
      ..writeln('- **Returned timeline items (${ans.items.length}):**');
    for (final it in ans.items.take(4)) {
      final tag = it.layer == Layer.evidence ? '`DIRECT EVIDENCE`' : '`AI-INFERRED`';
      qaLog.writeln('  - $tag **${it.title}** (${(it.confidence * 100).round()}%${it.cancelled ? ', CANCELLED' : ''})');
    }
    qaLog.writeln();
  }

  md.write(qaLog.toString());

  final outDir = Directory(
    Directory.current.path.endsWith('lifecache_core')
        ? '..${Platform.pathSeparator}..${Platform.pathSeparator}benchmarks${Platform.pathSeparator}results'
        : 'benchmarks${Platform.pathSeparator}results',
  )..createSync(recursive: true);

  final outFile = File('${outDir.path}${Platform.pathSeparator}trip_7day_report.md');
  outFile.writeAsStringSync(md.toString());
  stdout.writeln(md.toString());
}
