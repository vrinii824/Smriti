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
    for (final ev in events) {
      scoreEvent(ev, userConfirmed: ev.planned.any((e) => confirmedCalIds.contains(e.id)));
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

  void _assignTitles(List<Event> events) {
    for (var i = 0; i < events.length; i++) {
      final ev = events[i];
      final plan = ev.planned.isNotEmpty ? ev.planned.first.text : null;
      if (plan != null && plan.isNotEmpty) {
        ev.title = plan;
      } else if (ev.kind == EventKind.trip) {
        String? to;
        for (var j = i + 1; j < events.length; j++) {
          if (events[j].kind == EventKind.stay && events[j].placeName != null) {
            to = events[j].placeName;
            break;
          }
        }
        ev.title = to == null ? 'On the move' : 'Trip to $to';
      } else if (ev.placeName != null) {
        ev.title = 'At ${ev.placeName}';
      } else {
        ev.title = 'Activity (${ev.evidence.length} items)';
      }
    }
  }
}
