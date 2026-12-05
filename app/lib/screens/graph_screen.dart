import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/layer_badge.dart';

/// Visualizes the reconstructed Experience Graph for a selected day:
///  * Left column: Place nodes
///  * Center spine: DIRECT EVIDENCE Event nodes (solid) connected by `before` edges
///  * Right column: AI-INFERRED nodes (dashed) connected by `derivedFrom` edges
class GraphScreen extends StatefulWidget {
  const GraphScreen({super.key});

  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

class _GraphScreenState extends State<GraphScreen> {
  int _dayIndex = 1; // Default to Day 2 (Presentation Day on seed 42)

  DateTime _localDay(DateTime utc, Duration offset) {
    final l = utc.add(offset);
    return DateTime.utc(l.year, l.month, l.day);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final res = state.result;
    if (res == null || res.events.isEmpty) {
      return const Center(child: Text('Load data to visualize the Experience Graph.'));
    }

    final offset = state.config.utcOffset;
    final days = res.events.map((e) => _localDay(e.start, offset)).toSet().toList()..sort();
    final idx = _dayIndex.clamp(0, days.length - 1);
    final selectedDay = days[idx];

    final dayEvents = res.events.where((e) => _localDay(e.start, offset) == selectedDay).toList();
    final dayEventIds = dayEvents.map((e) => e.id).toSet();
    final dayInferred = res.inferred
        .where((inf) => _localDay(inf.start, offset) == selectedDay || inf.basedOnEventIds.any(dayEventIds.contains))
        .toList();
    final places = dayEvents.map((e) => e.placeName).whereType<String>().toSet().toList();

    final canvasHeight = math.max(420.0, dayEvents.length * 88.0 + 80.0);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('Temporal Experience Graph', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  Text(
                    '${res.graph.nodes.length} nodes · ${res.graph.edges.length} edges',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: days.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final d = days[i];
                    return ChoiceChip(
                      label: Text('Day ${i + 1} (${d.day}/${d.month})'),
                      selected: i == idx,
                      onSelected: (_) => setState(() => _dayIndex = i),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  LayerBadge.evidence(),
                  LayerBadge.inferred(),
                  const LayerBadge(
                    label: 'PLACE NODE',
                    color: AppTheme.primary,
                    background: Color(0xFFEFF6FF),
                    icon: Icons.place_outlined,
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: InteractiveViewer(
            constrained: false,
            boundaryMargin: const EdgeInsets.all(24),
            minScale: 0.7,
            maxScale: 2.0,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: CustomPaint(
                size: Size(MediaQuery.of(context).size.width.clamp(360.0, 620.0), canvasHeight),
                painter: _ExperienceGraphPainter(
                  events: dayEvents,
                  inferred: dayInferred,
                  places: places,
                  offset: offset,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ExperienceGraphPainter extends CustomPainter {
  final List<Event> events;
  final List<InferredEvent> inferred;
  final List<String> places;
  final Duration offset;

  _ExperienceGraphPainter({
    required this.events,
    required this.inferred,
    required this.places,
    required this.offset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 0. Subtle spatial dot-grid backdrop for 3D depth
    final dotPaint = Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.18);
    for (double x = 16; x < size.width; x += 28) {
      for (double y = 16; y < size.height; y += 28) {
        canvas.drawCircle(Offset(x, y), 1.2, dotPaint);
      }
    }

    final placeX = 64.0;
    final eventX = size.width * 0.48;
    final infX = size.width - 78.0;

    final placePos = <String, Offset>{};
    final placeStep = places.isEmpty ? 60.0 : (size.height - 60) / math.max(1, places.length);
    for (var i = 0; i < places.length; i++) {
      placePos[places[i]] = Offset(placeX, 44 + i * placeStep);
    }

    final eventPos = <String, Offset>{};
    for (var i = 0; i < events.length; i++) {
      eventPos[events[i].id] = Offset(eventX, 44 + i * 82.0);
    }

    final infPos = <String, Offset>{};
    for (var i = 0; i < inferred.length; i++) {
      final inf = inferred[i];
      double y = 60 + i * 95.0;
      if (inf.basedOnEventIds.isNotEmpty) {
        final ys = inf.basedOnEventIds.map((id) => eventPos[id]?.dy).whereType<double>().toList();
        if (ys.isNotEmpty) y = ys.reduce((a, b) => a + b) / ys.length;
      }
      infPos[inf.id] = Offset(infX, y);
    }

    // 1. Draw edges: before (event -> next event)
    final beforePaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 2;
    for (var i = 0; i + 1 < events.length; i++) {
      canvas.drawLine(eventPos[events[i].id]!, eventPos[events[i + 1].id]!, beforePaint);
    }

    // 2. Draw curved Bezier edges: atPlace (event -> place)
    final placeEdgePaint = Paint()
      ..color = AppTheme.primary.withValues(alpha: 0.34)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final ev in events) {
      if (ev.placeName != null && placePos.containsKey(ev.placeName)) {
        final a = eventPos[ev.id]!;
        final b = placePos[ev.placeName!]!;
        final ctrl = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - 14);
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
        canvas.drawPath(path, placeEdgePaint);
      }
    }

    // 3. Draw edges: derivedFrom (inferred -> backing events, dashed)
    final infEdgePaint = Paint()
      ..color = AppTheme.inferredColor.withValues(alpha: 0.7)
      ..strokeWidth = 1.5;
    for (final inf in inferred) {
      final p0 = infPos[inf.id]!;
      for (final bid in inf.basedOnEventIds) {
        final p1 = eventPos[bid];
        if (p1 != null) _drawDashedLine(canvas, p0, p1, infEdgePaint);
      }
    }

    // 4. Draw Place nodes
    for (final entry in placePos.entries) {
      _drawPill(
        canvas,
        entry.value,
        entry.key,
        const Color(0xFFEFF6FF),
        AppTheme.primary,
        dashed: false,
        maxWidth: 108,
      );
    }

    // 5. Draw Event nodes (DIRECT EVIDENCE — solid)
    for (final ev in events) {
      final t = hhmm(ev.start.add(offset));
      final label = '$t ${ev.title} (${ev.evidence.length})';
      _drawPill(
        canvas,
        eventPos[ev.id]!,
        label,
        ev.cancelled ? AppTheme.conflictTint : AppTheme.evidenceTint,
        ev.cancelled ? AppTheme.conflictColor : AppTheme.evidenceColor,
        dashed: false,
        maxWidth: 164,
      );
    }

    // 6. Draw Inferred nodes (AI-INFERRED — dashed)
    for (final inf in inferred) {
      _drawPill(
        canvas,
        infPos[inf.id]!,
        '${inf.title} (${(inf.confidence * 100).round()}%)',
        AppTheme.inferredTint,
        AppTheme.inferredColor,
        dashed: true,
        maxWidth: 130,
      );
    }
  }

  void _drawPill(
    Canvas canvas,
    Offset center,
    String text,
    Color bg,
    Color border, {
    required bool dashed,
    required double maxWidth,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: border),
      ),
      maxLines: 2,
      ellipsis: '…',
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth - 14);

    final rect = Rect.fromCenter(center: center, width: tp.width + 18, height: tp.height + 12);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(12));
    // Soft 3D elevation shadow beneath node
    final shadowRRect = RRect.fromRectAndRadius(rect.shift(const Offset(0, 4)), const Radius.circular(12));
    canvas.drawRRect(
      shadowRRect,
      Paint()
        ..color = border.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(rrect, Paint()..color = bg);

    final stroke = Paint()
      ..color = border
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    if (dashed) {
      final path = Path()..addRRect(rrect);
      for (final m in path.computeMetrics()) {
        var d = 0.0;
        while (d < m.length) {
          canvas.drawPath(m.extractPath(d, (d + 5).clamp(0, m.length)), stroke);
          d += 9;
        }
      }
    } else {
      canvas.drawRRect(rrect, stroke);
    }

    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  void _drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint) {
    final total = (b - a).distance;
    if (total == 0) return;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      final p0 = a + dir * d;
      final p1 = a + dir * math.min(d + 5, total);
      canvas.drawLine(p0, p1, paint);
      d += 9;
    }
  }

  @override
  bool shouldRepaint(covariant _ExperienceGraphPainter old) =>
      old.events != events || old.inferred != inferred || old.places != places;
}
