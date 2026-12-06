/// The pipeline: align → cluster → calendar/contradictions → confidence →
/// inference → titles → graph. Pure function of (evidence, config, overrides).
library;

import 'align.dart';
import 'cluster.dart';
import 'confidence.dart';
import 'contradict.dart';
import 'graph.dart';
import 'infer.dart';
import 'models.dart';

class EngineResult {
  final List<Evidence> aligned;
  final List<AlignmentNote> alignmentNotes;

  /// EVIDENCE layer.
  final List<Event> events;

  /// INFERRED layer (separate on purpose).
  final List<InferredEvent> inferred;
  final List<Conflict> conflicts;
  final ExperienceGraph graph;

  const EngineResult({
    required this.aligned,
    required this.alignmentNotes,
    required this.events,
    required this.inferred,
    required this.conflicts,
    required this.graph,
  });

  Evidence? evidenceById(String id) {
    for (final e in aligned) {
      if (e.id == id) return e;
    }
    return null;
  }

  Event? eventContaining(String evidenceId) {
    for (final ev in events) {
      if (ev.evidence.any((e) => e.id == evidenceId)) return ev;
    }
    return null;
  }
}

class LifeCacheEngine {
  final EngineConfig config;
  const LifeCacheEngine([this.config = const EngineConfig()]);

  EngineResult run(List<Evidence> raw, {Set<String> overrides = const {}}) {
    final aligned = alignEvidence(raw, config);
    final observed = clusterObserved(aligned.items, config);
    final cx = attachCalendarAndDetect(aligned.items, observed, config, overrides: overrides);
    final events = cx.events;

    final confirmedCalIds = {
      for (final c in cx.conflicts)
        if (c.kind == ConflictKind.cancelled && c.userOverride != null) c.evidenceIds.first,
    };
    final glitchedGeoIds = {
      for (final c in cx.conflicts)
        if (c.kind == ConflictKind.impossibleLocation && c.userOverride == null) c.evidenceIds.first,
    };
    for (final ev in events) {
      scoreEvent(
        ev,
        userConfirmed: ev.planned.any((e) => confirmedCalIds.contains(e.id)),
        glitchedGeoIds: glitchedGeoIds,
      );
    }

    final inferred = inferMissing(events, config);
    _assignTitles(events);
    final graph = buildGraph(events, inferred);
    return EngineResult(
      aligned: aligned.items,
      alignmentNotes: aligned.notes,
      events: events,
      inferred: inferred,
      conflicts: cx.conflicts,
      graph: graph,
    );
  }

  String _trimTitle(String raw, {int maxChars = 42}) {
    final clean = raw.trim();
    final runes = clean.runes.toList();
    if (runes.length <= maxChars) return clean;
    // Prefer a natural clause boundary before cutting mid-sentence
    for (final sep in const [' — ', ' – ', ' - ', '. ', '! ', '? ']) {
      final idx = clean.indexOf(sep);
      if (idx >= 10 && idx <= maxChars) {
        return clean.substring(0, idx).trim();
      }
    }
    var cut = String.fromCharCodes(runes.take(maxChars));
    final lastSpace = cut.lastIndexOf(' ');
    if (lastSpace > 16) cut = cut.substring(0, lastSpace);
    cut = cut.replaceAll(RegExp(r'[,;:\-–—\s]+$'), '');
    // Strip dangling trailing prepositions/adverbs after a word cut
    final words = cut.split(' ');
    const dangling = {'the', 'a', 'an', 'for', 'to', 'of', 'at', 'with', 'in', 'on', 'and', 'or', 'completely'};
    while (words.length > 3 && dangling.contains(words.last.toLowerCase())) {
      words.removeLast();
    }
    return words.join(' ').replaceAll(RegExp(r'[,;:\-–—\s]+$'), '');
  }

  void _assignTitles(List<Event> events) {
    for (var i = 0; i < events.length; i++) {
      final ev = events[i];
      final plan = ev.planned.isNotEmpty ? ev.planned.first.text.trim() : null;
      if (plan != null && plan.isNotEmpty) {
        ev.title = _trimTitle(plan, maxChars: 48);
        continue;
      }
      if (ev.kind == EventKind.trip) {
        String? to;
        for (var j = i + 1; j < events.length; j++) {
          if (events[j].kind == EventKind.stay && events[j].placeName != null) {
            to = events[j].placeName;
            break;
          }
        }
        ev.title = to == null ? 'On the move' : 'Trip to $to';
        continue;
      }

      // Extract a human-readable highlight: voice, document, descriptive location note, app, then chat
      String? descriptive;
      for (final type in const [
        SourceType.voiceNote,
        SourceType.document,
        SourceType.location,
        SourceType.appActivity,
        SourceType.message,
      ]) {
        for (final item in ev.observed.where((e) => e.type == type)) {
          final clean = item.text.trim();
          if (clean.isNotEmpty &&
              !clean.startsWith('IMG_') &&
              !clean.startsWith('PXL_') &&
              !clean.startsWith('Arrived') &&
              !clean.startsWith('Left') &&
              !clean.startsWith('Checked in at') &&
              !clean.startsWith('Photo at')) {
            descriptive = _trimTitle(clean);
            break;
          }
        }
        if (descriptive != null) break;
      }

      if (descriptive != null) {
        ev.title = descriptive;
      } else if (ev.placeName != null && ev.placeName!.trim().isNotEmpty) {
        final photoCount = ev.observed.where((e) => e.type == SourceType.photo).length;
        ev.title = photoCount >= 2 ? 'Moments at ${ev.placeName}' : 'Visit to ${ev.placeName}';
      } else {
        final hasPhoto = ev.observed.any((e) => e.type == SourceType.photo);
        final hasShot = ev.observed.any((e) => e.type == SourceType.screenshot);
        final hasVoice = ev.observed.any((e) => e.type == SourceType.voiceNote);
        final hasDoc = ev.observed.any((e) => e.type == SourceType.document);
        final localHour = ev.start.add(config.utcOffset).hour;
        final timeBucket = localHour < 12
            ? 'Morning'
            : (localHour < 17 ? 'Afternoon' : (localHour < 21 ? 'Evening' : 'Late-Night'));
        if (hasVoice) {
          ev.title = '$timeBucket Voice Memory';
        } else if (hasDoc) {
          ev.title = '$timeBucket Saved Document';
        } else if (hasPhoto) {
          final n = ev.observed.where((e) => e.type == SourceType.photo).length;
          ev.title = n > 1 ? '$timeBucket Photo Story ($n)' : '$timeBucket Snapshot';
        } else if (hasShot) {
          ev.title = '$timeBucket Screenshot Capture';
        } else {
          ev.title = '$timeBucket Moment';
        }
      }
    }
  }
}
