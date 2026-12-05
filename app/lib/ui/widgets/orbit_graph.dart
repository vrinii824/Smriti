import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';

import '../depth_math.dart';
import '../theme/tokens.dart';

/// Pure-Flutter 3D Orbit Experience Graph (`CustomPainter`).
///
/// Places reconstructed Events along a 3D helix, Places on an inner ring, and
/// AI-Inferred gaps on an outer orbital ring. Uses [project3D] from
/// `depth_math.dart`, depth-sorts back-to-front (painter's algorithm), slowly
/// auto-rotates, and responds to finger drag rotation.
class OrbitGraph extends StatefulWidget {
  final List<Event> events;
  final List<InferredEvent> inferred;
  final List<String> places;
  final Duration utcOffset;
  final bool liteMode;

  const OrbitGraph({
    super.key,
    required this.events,
    required this.inferred,
    required this.places,
    required this.utcOffset,
    this.liteMode = false,
  });

  @override
  State<OrbitGraph> createState() => _OrbitGraphState();
}

class _OrbitGraphState extends State<OrbitGraph> with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  double _yawOffset = 0.0;
  double _pitch = 0.28;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: const Duration(seconds: 24));
    if (!widget.liteMode) _spin.repeat();
  }

  @override
  void didUpdateWidget(covariant OrbitGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.liteMode && _spin.isAnimating) {
      _spin.stop();
    } else if (!widget.liteMode && !_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final lite = widget.liteMode || reduce;

    return GestureDetector(
      onPanUpdate: (d) {
        setState(() {
          _yawOffset += d.delta.dx * 0.012;
          _pitch = (_pitch + d.delta.dy * 0.008).clamp(-1.0, 1.0);
        });
      },
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _spin,
          builder: (_, _) {
            final yaw = _yawOffset + (lite ? 0.4 : _spin.value * 2 * math.pi);
            return CustomPaint(
              size: Size.infinite,
              painter: _OrbitPainter(
                events: widget.events,
                inferred: widget.inferred,
                places: widget.places,
                yaw: yaw,
                pitch: _pitch,
                utcOffset: widget.utcOffset,
                isDark: isDark,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Node3D {
  final String id;
  final String label;
  final double x, y, z;
  final bool isInferred;
  final bool isPlace;
  final bool cancelled;
  const _Node3D(
    this.id,
    this.label,
    this.x,
    this.y,
    this.z, {
    this.isInferred = false,
    this.isPlace = false,
    this.cancelled = false,
  });
}

class _OrbitPainter extends CustomPainter {
  final List<Event> events;
  final List<InferredEvent> inferred;
  final List<String> places;
  final double yaw;
  final double pitch;
  final Duration utcOffset;
  final bool isDark;

  _OrbitPainter({
    required this.events,
    required this.inferred,
    required this.places,
    required this.yaw,
    required this.pitch,
    required this.utcOffset,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final radius = math.min(size.width, size.height) * 0.34;

    // 1. Build 3D coordinates (Memory Helix layout)
    final nodes = <_Node3D>[];
    final nEv = math.max(1, events.length);
    for (var i = 0; i < events.length; i++) {
      final ev = events[i];
      final angle = (i / nEv) * 2 * math.pi;
      final y = ((i / nEv) - 0.5) * radius * 1.45;
      nodes.add(_Node3D(
        ev.id,
        '${hhmm(ev.start.add(utcOffset))} ${ev.title}',
        math.cos(angle) * radius,
        y,
        math.sin(angle) * radius,
        cancelled: ev.cancelled,
      ));
    }

    final nPl = math.max(1, places.length);
    for (var i = 0; i < places.length; i++) {
      final angle = (i / nPl) * 2 * math.pi + 0.5;
      nodes.add(_Node3D(
        'place:${places[i]}',
        places[i],
        math.cos(angle) * radius * 0.52,
        0,
        math.sin(angle) * radius * 0.52,
        isPlace: true,
      ));
    }

    final nInf = math.max(1, inferred.length);
    for (var i = 0; i < inferred.length; i++) {
      final inf = inferred[i];
      final angle = (i / nInf) * 2 * math.pi + 1.1;
      nodes.add(_Node3D(
        inf.id,
        'AI: ${inf.title}',
        math.cos(angle) * radius * 1.18,
        ((i % 2 == 0) ? -1 : 1) * radius * 0.42,
        math.sin(angle) * radius * 1.18,
        isInferred: true,
      ));
    }

    // 2. Project all 3D nodes
    final projected = <String, ( _Node3D, ProjectedPoint )>{};
    for (final n in nodes) {
      projected[n.id] = (n, project3D(n.x, n.y, n.z, yaw: yaw, pitch: pitch, cx: cx, cy: cy));
    }

    // 3. Draw orbital reference ring
    final ringPaint = Paint()
      ..color = HelixTokens.accent.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final ringPts = <Offset>[];
    for (var k = 0; k <= 36; k++) {
      final a = (k / 36) * 2 * math.pi;
      final p = project3D(math.cos(a) * radius, 0, math.sin(a) * radius, yaw: yaw, pitch: pitch, cx: cx, cy: cy);
      ringPts.add(Offset(p.sx, p.sy));
    }
    final ringPath = Path()..addPolygon(ringPts, true);
    canvas.drawPath(ringPath, ringPaint);

    // 4. Draw edges: chronological helix spine + atPlace + derivedFrom
    final spinePaint = Paint()
      ..color = HelixTokens.evidence.withValues(alpha: 0.45)
      ..strokeWidth = 1.8;
    for (var i = 0; i + 1 < events.length; i++) {
      final a = projected[events[i].id]!.$2;
      final b = projected[events[i + 1].id]!.$2;
      canvas.drawLine(Offset(a.sx, a.sy), Offset(b.sx, b.sy), spinePaint);
    }

    final placePaint = Paint()
      ..color = HelixTokens.accent.withValues(alpha: 0.25)
      ..strokeWidth = 1.1;
    for (final ev in events) {
      if (ev.placeName != null && projected.containsKey('place:${ev.placeName}')) {
        final a = projected[ev.id]!.$2;
        final b = projected['place:${ev.placeName}']!.$2;
        canvas.drawLine(Offset(a.sx, a.sy), Offset(b.sx, b.sy), placePaint);
      }
    }

    final infEdgePaint = Paint()
      ..color = HelixTokens.inferred.withValues(alpha: 0.55)
      ..strokeWidth = 1.2;
    for (final inf in inferred) {
      final a = projected[inf.id]!.$2;
      for (final bid in inf.basedOnEventIds) {
        final b = projected[bid]?.$2;
        if (b != null) canvas.drawLine(Offset(a.sx, a.sy), Offset(b.sx, b.sy), infEdgePaint);
      }
    }

    // 5. Painter's algorithm: sort nodes back-to-front by projected depth
    final sorted = projected.values.toList()..sort((a, b) => b.$2.depth.compareTo(a.$2.depth));

    for (final entry in sorted) {
      final n = entry.$1;
      final p = entry.$2;
      final pos = Offset(p.sx, p.sy);
      final r = (n.isPlace ? 9.0 : 12.0) * p.scale;
      final alpha = p.scale.clamp(0.45, 1.0);

      if (n.isInferred) {
        // Hollow amber ghost ring for AI-INFERRED
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..color = HelixTokens.inferred.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      } else if (n.isPlace) {
        // Electric cyan double-ring for Place
        canvas.drawCircle(pos, r, Paint()..color = HelixTokens.accent.withValues(alpha: alpha * 0.25));
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..color = HelixTokens.accent.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      } else {
        // Solid glowing crystal orb for DIRECT EVIDENCE
        final col = n.cancelled ? HelixTokens.conflict : HelixTokens.evidence;
        canvas.drawCircle(
          pos,
          r * 1.5,
          Paint()
            ..color = col.withValues(alpha: alpha * 0.28)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        canvas.drawCircle(pos, r, Paint()..color = col.withValues(alpha: alpha));
        canvas.drawCircle(pos.translate(-r * 0.28, -r * 0.28), r * 0.28, Paint()..color = Colors.white.withValues(alpha: 0.6));
      }

      // Label only front-half nodes so the 3D cloud stays super legible
      if (p.scale >= 0.78) {
        final tp = TextPainter(
          text: TextSpan(
            text: n.label,
            style: TextStyle(
              fontSize: (10.5 * p.scale).clamp(8.5, 12.0),
              fontWeight: FontWeight.w700,
              color: (isDark ? HelixTokens.textPrimary : const Color(0xFF0F172A)).withValues(alpha: alpha),
            ),
          ),
          maxLines: 1,
          ellipsis: '…',
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 130);
        tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy + r + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter old) =>
      old.isDark != isDark || old.yaw != yaw || old.pitch != pitch || old.events != events || old.inferred != inferred;
}
