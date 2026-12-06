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

const _hinglishAliases = <String, List<String>>{
  'kahan': ['location', 'place', 'where'],
  'kidhar': ['location', 'place', 'where'],
  'gaya': ['visit', 'trip', 'travel'],
  'nahi': ['cancel', 'skip'],
  'chhod': ['cancel', 'skip'],
  'tasveer': ['photo', 'image', 'picture'],
  'pic': ['photo', 'picture'],
  'pics': ['photo', 'picture'],
  'audio': ['voice', 'recorded', 'recording'],
  'recording': ['voice', 'audio'],
  'slides': ['presentation', 'deck'],
  'ppt': ['presentation', 'deck'],
  'file': ['document', 'pdf', 'shared'],
  'pdf': ['document', 'shared'],
  'kal': ['yesterday'],
  'aaj': ['today'],
  'guruvar': ['thursday'],
};

QueryAnswer answerQuery(
  EngineResult r,
  String question, {
  EngineConfig cfg = const EngineConfig(),
  Duration window = const Duration(minutes: 90),
}) {
  final q = question.toLowerCase();
  final rawTokens = tokenize(question).where((t) => !_weekdays.contains(t)).toList();
  final expandedTokens = <String>{
    ...rawTokens,
    for (final t in rawTokens) ...?_hinglishAliases[t],
  }.toList();

  if (r.events.isEmpty) {
    return QueryAnswer(question, 'Your memory vault is empty — sync your phone or capture a moment to ask questions.', null, const []);
  }

  // --- day hint -----------------------------------------------------------
  DateTime localDay(DateTime t) {
    final l = t.add(cfg.utcOffset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  final lastDay = r.events.map((e) => localDay(e.start)).reduce((a, b) => a.isAfter(b) ? a : b);
  DateTime? day;
  String dayNote = '';
  if (q.contains('yesterday') || q.contains('kal')) {
    day = lastDay.subtract(const Duration(days: 1));
    dayNote = 'yesterday';
  } else if (q.contains('today') || q.contains('aaj')) {
    day = lastDay;
    dayNote = 'today';
  } else {
    for (var i = 0; i < 7; i++) {
      if (q.contains(_weekdays[i]) || expandedTokens.contains(_weekdays[i])) {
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
      final dNum = int.parse(m.group(1)!);
      final mNum = int.parse(m.group(2)!);
      if (mNum >= 1 && mNum <= 12 && dNum >= 1 && dNum <= 31) {
        day = DateTime.utc(lastDay.year, mNum, dNum);
        dayNote = m.group(0)!;
      }
    }
  }

  // --- Broad conversational intents ALWAYS return chronological timeline items ---
  final allTimeline = buildTimeline(r);
  final dayFilteredTimeline =
      day == null ? allTimeline : allTimeline.where((it) => localDay(it.start) == day).toList();
  final effectiveTimeline = dayFilteredTimeline.isNotEmpty ? dayFilteredTimeline : allTimeline;

  if (q.contains('summar') ||
      q.contains('recap') ||
      q.contains('overview') ||
      q.contains('my day') ||
      q.contains('my week') ||
      q.contains('my trip') ||
      q.contains('what did i do')) {
    final evItems = effectiveTimeline.where((i) => i.layer == Layer.evidence).toList();
    final infItems = effectiveTimeline.where((i) => i.layer == Layer.inferred).toList();
    return QueryAnswer(
      question,
      'Chronological recap (${evItems.length} moments, ${infItems.length} estimated bridges).',
      r.events.where((e) => !e.cancelled).firstOrNull,
      effectiveTimeline,
    );
  }

  if (q.contains('where have i been') ||
      q.contains('places i visited') ||
      q.contains('where was i') ||
      q.contains('my location') ||
      q.contains('kahan') ||
      q.contains('kidhar')) {
    final placed = effectiveTimeline
        .where((i) => i.layer == Layer.inferred || (!i.cancelled && i.subtitle.contains('·')))
        .toList();
    final outItems = placed.isNotEmpty ? placed : effectiveTimeline;
    final latestPlaced = r.events.where((e) => !e.cancelled && e.placeName != null).lastOrNull;
    return QueryAnswer(
      question,
      'Places visited in chronological order.',
      latestPlaced,
      outItems,
    );
  }

  if (q.contains('conflict') || q.contains('reality check') || q.contains('plans change') || q.contains('mismatch')) {
    final conflictEventIds = <String>{};
    for (final c in r.conflicts) {
      for (final eid in c.evidenceIds) {
        final ev = r.eventContaining(eid);
        if (ev != null) conflictEventIds.add(ev.id);
      }
    }
    final related = effectiveTimeline.where((i) => conflictEventIds.contains(i.id)).toList();
    return QueryAnswer(
      question,
      '${r.conflicts.length} Reality Checks detected across your timeline.',
      r.events.where((e) => conflictEventIds.contains(e.id)).firstOrNull,
      related.isNotEmpty ? related : effectiveTimeline,
    );
  }

  if (q.contains('estimated') || q.contains('inferred') || q.contains('travel gap') || q.contains('missing')) {
    final infOnly = effectiveTimeline.where((i) => i.layer == Layer.inferred).toList();
    return QueryAnswer(
      question,
      '${infOnly.length} estimated bridge(s) kept separate from direct proof.',
      null,
      infOnly.isNotEmpty ? infOnly : effectiveTimeline,
    );
  }

  // --- Modality-focused query shortcuts (photos / voice / documents) ------
  SourceType? wantedModality;
  if (q.contains('voice') || q.contains('audio') || q.contains('record')) {
    wantedModality = SourceType.voiceNote;
  } else if (q.contains('document') || q.contains('pdf') || q.contains('receipt') || q.contains('handout')) {
    wantedModality = SourceType.document;
  } else if (q.contains('screenshot')) {
    wantedModality = SourceType.screenshot;
  } else if (q.contains('photo') || q.contains('pic') || q.contains('tasveer') || q.contains('selfie')) {
    wantedModality = SourceType.photo;
  }

  // --- BM25-inspired TF-IDF scoring ---------------------------------------
  List<String> docOf(Event ev) => [
        ...tokenize(ev.title),
        ...tokenize(ev.placeName ?? ''),
        if (ev.cancelled) ...['cancelled', 'cancel', 'skipped'],
        for (final e in ev.evidence) ...[
          ...tokenize('${e.text} ${e.placeName ?? ''} ${e.type.name}'),
          if (e.type == SourceType.voiceNote) ...['voice', 'audio', 'recording'],
          if (e.type == SourceType.document) ...['document', 'pdf', 'file'],
        ],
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
  final candidates = r.events.where((ev) => day == null || localDay(ev.start) == day).toList();
  final usedDayFilter = candidates.isNotEmpty && day != null;
  final pool = usedDayFilter ? candidates : r.events;
  if (!usedDayFilter) dayNote = '';

  for (final ev in pool) {
    final d = docs[ev.id]!;
    var s = 0.0;
    for (final t in expandedTokens) {
      final tf = d.where((x) => x == t || (t.length >= 4 && x.startsWith(t))).length;
      if (tf == 0) continue;
      s += (1 + math.log(tf)) * math.log(1 + n / (df[t] ?? 1));
    }
    if (wantedModality != null && ev.evidence.any((e) => e.type == wantedModality)) {
      s += 1.5;
    }
    final askingCancel = q.contains('cancel') || q.contains('skip') || q.contains('nahi');
    if (askingCancel && ev.cancelled) {
      s *= 1.8;
    } else {
      s *= 0.5 + 0.5 * ev.confidence;
    }
    if (s > bestScore) {
      bestScore = s;
      best = ev;
    }
  }

  if (best == null) {
    if (day != null && candidates.isNotEmpty) {
      best = candidates.first;
    } else {
      return QueryAnswer(
        question,
        'No direct match found for "$question"${dayNote.isEmpty ? '' : ' on $dayNote'}.',
        null,
        const [],
      );
    }
  }

  final ws = best.start.subtract(window), we = best.end.add(window);
  final items = buildTimeline(r).where((it) => it.end.isAfter(ws) && it.start.isBefore(we)).toList();
  final placeStr = best.placeName != null ? ' at ${best.placeName}' : '';
  final interp = 'Reconstructed around "${best.title}"$placeStr (${hhmm(best.start.add(cfg.utcOffset))}–${hhmm(best.end.add(cfg.utcOffset))})'
      '${dayNote.isEmpty ? '' : ' · $dayNote'}.';
  return QueryAnswer(question, interp, best, items);
}
