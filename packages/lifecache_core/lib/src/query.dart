/// Step 7 — Timeline view model and the rule-based query engine.
///
/// The query engine is NOT a language model. It:
///  1. extracts a day hint (today / yesterday / weekday name / dd-mm),
///  2. tokenizes the question (stop-words removed),
///  3. scores each event with TF-IDF over its title, place and evidence text,
///  4. returns the best event plus its neighbours (evidence AND inferred items
///     within ±[window]) in time order — every item keeps its EVIDENCE/INFERRED badge.
library;

import 'dart:math' as math;

import 'engine.dart';
import 'models.dart';
import 'util.dart';

class TimelineItem {
  final Layer layer;
  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
  final double confidence;
  final bool cancelled;
  final String subtitle;
  const TimelineItem({
    required this.layer,
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.confidence,
    this.cancelled = false,
    this.subtitle = '',
  });
}

/// Merged, time-ordered timeline. Layers stay distinguishable via [TimelineItem.layer].
List<TimelineItem> buildTimeline(EngineResult r) {
  final items = <TimelineItem>[
    for (final ev in r.events)
      TimelineItem(
        layer: Layer.evidence,
        id: ev.id,
        title: ev.title,
        start: ev.start,
        end: ev.end,
        confidence: ev.confidence,
        cancelled: ev.cancelled,
        subtitle: '${ev.evidence.length} evidence item${ev.evidence.length == 1 ? '' : 's'}'
            '${ev.placeName != null ? ' · ${ev.placeName}' : ''}',
      ),
    for (final inf in r.inferred)
      TimelineItem(
        layer: Layer.inferred,
        id: inf.id,
        title: inf.title,
        start: inf.start,
        end: inf.end,
        confidence: inf.confidence,
        subtitle: inf.rationale,
      ),
  ];
  items.sort((a, b) {
    final c = a.start.compareTo(b.start);
    return c != 0 ? c : a.layer.index - b.layer.index;
  });
  return items;
}

class QueryAnswer {
  final String question;
  final String interpretation;
  final Event? focus;
  final List<TimelineItem> items;
  const QueryAnswer(this.question, this.interpretation, this.focus, this.items);
}

const _weekdays = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

QueryAnswer answerQuery(
  EngineResult r,
  String question, {
  EngineConfig cfg = const EngineConfig(),
  Duration window = const Duration(minutes: 90),
}) {
  final q = question.toLowerCase();
  final tokens = tokenize(question).where((t) => !_weekdays.contains(t)).toList();
  if (r.events.isEmpty) return QueryAnswer(question, 'No events yet.', null, const []);

  // --- day hint -----------------------------------------------------------
  DateTime localDay(DateTime t) {
    final l = t.add(cfg.utcOffset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  final lastDay = r.events.map((e) => localDay(e.start)).reduce((a, b) => a.isAfter(b) ? a : b);
  DateTime? day;
  String dayNote = '';
  if (q.contains('yesterday')) {
    day = lastDay.subtract(const Duration(days: 1));
    dayNote = 'yesterday';
  } else if (q.contains('today')) {
    day = lastDay;
    dayNote = 'today';
  } else {
    for (var i = 0; i < 7; i++) {
      if (q.contains(_weekdays[i])) {
        var d = lastDay;
        while (d.weekday != i + 1) {
          d = d.subtract(const Duration(days: 1));
        }
        day = d;
        dayNote = _weekdays[i];
      }
    }
    final m = RegExp(r'\b(\d{1,2})[/-](\d{1,2})\b').firstMatch(q);
    if (m != null) {
      day = DateTime.utc(lastDay.year, int.parse(m.group(2)!), int.parse(m.group(1)!));
      dayNote = m.group(0)!;
    }
  }

  // --- TF-IDF scoring -----------------------------------------------------
  List<String> docOf(Event ev) => [
        ...tokenize(ev.title),
        ...tokenize(ev.placeName ?? ''),
        if (ev.cancelled) 'cancelled',
        for (final e in ev.evidence) ...tokenize('${e.text} ${e.placeName ?? ''}'),
      ];
  final docs = {for (final ev in r.events) ev.id: docOf(ev)};
  final df = <String, int>{};
  for (final d in docs.values) {
    for (final t in d.toSet()) {
      df[t] = (df[t] ?? 0) + 1;
    }
  }
  final n = r.events.length;
  Event? best;
  var bestScore = 0.0;
  for (final ev in r.events) {
    if (day != null && localDay(ev.start) != day) continue;
    final d = docs[ev.id]!;
    var s = 0.0;
    for (final t in tokens) {
      final tf = d.where((x) => x == t).length;
      if (tf == 0) continue;
      s += (1 + math.log(tf)) * math.log(1 + n / (df[t] ?? 1));
    }
    final askingCancel = q.contains('cancel') || q.contains('skip');
    if (askingCancel && ev.cancelled) {
      s *= 1.6;
    } else {
      s *= 0.5 + 0.5 * ev.confidence; // prefer well-supported events on ties
    }
    if (s > bestScore) {
      bestScore = s;
      best = ev;
    }
  }

  if (best == null) {
    final what = tokens.isEmpty ? 'your question' : tokens.join(', ');
    return QueryAnswer(question, 'No event matched "$what"${dayNote.isEmpty ? '' : ' on $dayNote'}.', null, const []);
  }

  final ws = best.start.subtract(window), we = best.end.add(window);
  final items = buildTimeline(r).where((it) => it.end.isAfter(ws) && it.start.isBefore(we)).toList();
  final interp = 'Matched keywords [${tokens.join(', ')}]${dayNote.isEmpty ? '' : ' on $dayNote'} → '
      '"${best.title}" (${hhmm(best.start.add(cfg.utcOffset))}). Showing ±${window.inMinutes} min around it.';
  return QueryAnswer(question, interp, best, items);
}
