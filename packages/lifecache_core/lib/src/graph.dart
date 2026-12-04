/// Step 6 — Experience graph.
///
/// Nodes: evidence, event, inferred, place.
/// Edges: partOf (evidence→event), atPlace (event→place), before (event→next event),
///        derivedFrom (inferred→events it was reasoned from).
/// Inferred nodes are tagged with Layer.inferred so the UI and the database can
/// never confuse them with evidence.
library;

import 'models.dart';

enum NodeKind { evidence, event, inferred, place }

enum EdgeKind { partOf, atPlace, before, derivedFrom }

class GraphNode {
  final String id;
  final NodeKind kind;
  final String label;
  final Layer layer;
  const GraphNode(this.id, this.kind, this.label, this.layer);
}

class GraphEdge {
  final String from;
  final String to;
  final EdgeKind kind;
  const GraphEdge(this.from, this.to, this.kind);
}

class ExperienceGraph {
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;
  const ExperienceGraph(this.nodes, this.edges);

  Iterable<GraphEdge> edgesFrom(String id) => edges.where((e) => e.from == id);
  Iterable<GraphEdge> edgesTo(String id) => edges.where((e) => e.to == id);
}

ExperienceGraph buildGraph(List<Event> events, List<InferredEvent> inferred) {
  final nodes = <GraphNode>[];
  final edges = <GraphEdge>[];
  final places = <String>{};
  final sorted = [...events]..sort((a, b) => a.start.compareTo(b.start));

  for (final ev in sorted) {
    nodes.add(GraphNode(ev.id, NodeKind.event, ev.title, Layer.evidence));
    for (final e in ev.evidence) {
      nodes.add(GraphNode(e.id, NodeKind.evidence, '${e.type.name}: ${e.text}', Layer.evidence));
      edges.add(GraphEdge(e.id, ev.id, EdgeKind.partOf));
    }
    if (ev.placeName != null) {
      final pid = 'place:${ev.placeName}';
      if (places.add(pid)) nodes.add(GraphNode(pid, NodeKind.place, ev.placeName!, Layer.evidence));
      edges.add(GraphEdge(ev.id, pid, EdgeKind.atPlace));
    }
  }
  for (var i = 0; i + 1 < sorted.length; i++) {
    edges.add(GraphEdge(sorted[i].id, sorted[i + 1].id, EdgeKind.before));
  }
  for (final inf in inferred) {
    nodes.add(GraphNode(inf.id, NodeKind.inferred, inf.title, Layer.inferred));
    for (final b in inf.basedOnEventIds) {
      edges.add(GraphEdge(inf.id, b, EdgeKind.derivedFrom));
    }
  }
  return ExperienceGraph(nodes, edges);
}
