import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lifecache_core/lifecache_core.dart';

import '../depth_math.dart';
import '../theme/tokens.dart';

/// Pure-Flutter 3D Orbit Experience Graph (`CustomPainter` with `repaint` Listenable).
///
/// Zero 120Hz widget rebuilds, zero `MaskFilter.blur`, zero `TextPainter.layout()`
/// inside `paint()`, expansive 3D double-ring projection, docked bottom callout pill
/// that never overlaps orbs, and real `onTapUp` hit-testing.
class OrbitGraph extends StatefulWidget {
  final List<Event> events;
  final List<InferredEvent> inferred;
  final List<String> places;
  final Duration utcOffset;
  final bool liteMode;
  final bool paused;
  final ValueChanged<String>? onEventTap;

  const OrbitGraph({
    super.key,
    required this.events,
    required this.inferred,
    required this.places,
    required this.utcOffset,
    this.liteMode = false,
    this.paused = false,
    this.onEventTap,
  });

  @override
  State<OrbitGraph> createState() => _OrbitGraphState();
}

class _OrbitGraphState extends State<OrbitGraph> with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  final ValueNotifier<double> _yawOffset = ValueNotifier<double>(0.0);
  final ValueNotifier<double> _pitch = ValueNotifier<double>(0.26);
  final ValueNotifier<String?> _focusLabel = ValueNotifier<String?>(null);
  final List<({String id, Offset pos, double r, bool isEvent, String label})> _hitTargets = [];
  bool _reduceMotion = false;
  bool _isRouteCurrent = true;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: const Duration(seconds: 38));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant OrbitGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpin();
  }

  void _syncSpin() {
    final shouldRun = !widget.liteMode && !widget.paused && !_reduceMotion && _isRouteCurrent;
    if (shouldRun && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!shouldRun && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _yawOffset.dispose();
    _pitch.dispose();
    _focusLabel.dispose();
    super.dispose();
  }

  void _handleTap(Offset tap) {
    for (var i = _hitTargets.length - 1; i >= 0; i--) {
      final t = _hitTargets[i];
      if ((tap - t.pos).distance <= math.max(24.0, t.r + 12.0)) {
        if (t.isEvent && widget.onEventTap != null) {
          widget.onEventTap!(t.id);
        } else {
          _focusLabel.value = t.label;
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lite = widget.liteMode || _reduceMotion;

    return Stack(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (d) {
            _yawOffset.value += d.delta.dx * 0.011;
            _pitch.value = (_pitch.value + d.delta.dy * 0.007).clamp(-0.95, 0.95);
          },
          onTapUp: (d) => _handleTap(d.localPosition),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _OrbitPainter(
                events: widget.events,
                inferred: widget.inferred,
                places: widget.places,
                spin: _spin,
                yawOffset: _yawOffset,
                pitch: _pitch,
                liteMode: lite,
                utcOffset: widget.utcOffset,
                isDark: isDark,
                hitTargetsOut: _hitTargets,
                onFrontHeroChanged: (lbl) {
                  if (_focusLabel.value != lbl) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _focusLabel.value = lbl;
                    });
                  }
                },
              ),
            ),
          ),
        ),

        // Docked bottom callout pill (never covers 3D orbs and never truncates prematurely!)
        Positioned(
          left: 14,
          right: 64,
          bottom: 12,
          child: ValueListenableBuilder<String?>(
            valueListenable: _focusLabel,
            builder: (_, label, _) {
              if (label == null || label.isEmpty) return const SizedBox.shrink();
              return Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xE60A1224) : Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(HelixTokens.rPill),
                    border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.55)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: HelixTokens.evidenceGlow),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? HelixTokens.textPrimary : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Compact Re-Center button
        Positioned(
          right: 12,
          bottom: 8,
          child: IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            tooltip: 'Re-center 3D Galaxy',
            onPressed: () {
              _yawOffset.value = 0.0;
              _pitch.value = 0.26;
            },
            icon: const Icon(Icons.center_focus_strong_rounded, size: 17),
          ),
        ),
      ],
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
  final Animation<double> spin;
  final ValueNotifier<double> yawOffset;
  final ValueNotifier<double> pitch;
  final bool liteMode;
  final Duration utcOffset;
  final bool isDark;
  final List<({String id, Offset pos, double r, bool isEvent, String label})> hitTargetsOut;
  final ValueChanged<String> onFrontHeroChanged;

  String? _lastHeroReported;

  _OrbitPainter({
    required this.events,
    required this.inferred,
    required this.places,
    required this.spin,
    required this.yawOffset,
    required this.pitch,
    required this.liteMode,
    required this.utcOffset,
    required this.isDark,
    required this.hitTargetsOut,
    required this.onFrontHeroChanged,
  }) : super(repaint: Listenable.merge([spin, yawOffset, pitch]));

  @override
  void paint(Canvas canvas, Size size) {
    hitTargetsOut.clear();
    final yaw = yawOffset.value + (liteMode ? 0.45 : spin.value * 2 * math.pi);
    final pAngle = pitch.value;

    final cx = size.width / 2;
    // Shift center slightly upward to leave clean breathing room for docked bottom callout pill
    final cy = size.height * 0.45;
    final radius = math.min(size.width, size.height) * 0.42;

    final nodes = <_Node3D>[];
    final nEv = math.max(1, events.length);
    for (var i = 0; i < events.length; i++) {
      final ev = events[i];
      final angle = (i / nEv) * 2 * math.pi;
      final y = ((i / nEv) - 0.5) * radius * 1.15;
      nodes.add(_Node3D(
        ev.id,
        '${hhmm(ev.start.add(utcOffset))} · ${ev.title}',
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
        math.cos(angle) * radius * 0.50,
        0,
        math.sin(angle) * radius * 0.50,
        isPlace: true,
      ));
    }

    final nInf = math.max(1, inferred.length);
    for (var i = 0; i < inferred.length; i++) {
      final inf = inferred[i];
      final angle = (i / nInf) * 2 * math.pi + 1.1;
      nodes.add(_Node3D(
        inf.id,
        'Estimated · ${inf.title}',
        math.cos(angle) * radius * 1.12,
        ((i % 2 == 0) ? -1 : 1) * radius * 0.36,
        math.sin(angle) * radius * 1.12,
        isInferred: true,
      ));
    }

    final projected = <String, (_Node3D, ProjectedPoint)>{};
    for (final n in nodes) {
      projected[n.id] = (n, project3D(n.x, n.y, n.z, yaw: yaw, pitch: pAngle, cx: cx, cy: cy));
    }

    // Primary + tilted secondary orbital reference rings for cinematic depth
    final ringPaint = Paint()
      ..color = HelixTokens.accent.withValues(alpha: isDark ? 0.16 : 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final ring1 = <Offset>[];
    final ring2 = <Offset>[];
    for (var k = 0; k <= 32; k++) {
      final a = (k / 32) * 2 * math.pi;
      final p1 = project3D(math.cos(a) * radius, 0, math.sin(a) * radius, yaw: yaw, pitch: pAngle, cx: cx, cy: cy);
      ring1.add(Offset(p1.sx, p1.sy));
      final p2 = project3D(
        math.cos(a) * radius * 0.78,
        math.sin(a) * radius * 0.34,
        math.sin(a) * radius * 0.78,
        yaw: yaw * 0.7,
        pitch: pAngle + 0.3,
        cx: cx,
        cy: cy,
      );
      ring2.add(Offset(p2.sx, p2.sy));
    }
    canvas.drawPath(Path()..addPolygon(ring1, true), ringPaint);
    canvas.drawPath(
      Path()..addPolygon(ring2, true),
      Paint()
        ..color = HelixTokens.accentIndigo.withValues(alpha: isDark ? 0.14 : 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Chronological spine
    final spinePaint = Paint()
      ..color = HelixTokens.evidence.withValues(alpha: 0.48)
      ..strokeWidth = 1.7;
    for (var i = 0; i + 1 < events.length; i++) {
      final a = projected[events[i].id]!.$2;
      final b = projected[events[i + 1].id]!.$2;
      canvas.drawLine(Offset(a.sx, a.sy), Offset(b.sx, b.sy), spinePaint);
    }

    // Place connections
    final placePaint = Paint()
      ..color = HelixTokens.accent.withValues(alpha: 0.24)
      ..strokeWidth = 1.0;
    for (final ev in events) {
      if (ev.placeName != null && projected.containsKey('place:${ev.placeName}')) {
        final a = projected[ev.id]!.$2;
        final b = projected['place:${ev.placeName}']!.$2;
        canvas.drawLine(Offset(a.sx, a.sy), Offset(b.sx, b.sy), placePaint);
      }
    }

    // Estimated bridge edges
    final infEdgePaint = Paint()
      ..color = HelixTokens.inferred.withValues(alpha: 0.52)
      ..strokeWidth = 1.2;
    for (final inf in inferred) {
      final a = projected[inf.id]!.$2;
      for (final bid in inf.basedOnEventIds) {
        final b = projected[bid]?.$2;
        if (b != null) canvas.drawLine(Offset(a.sx, a.sy), Offset(b.sx, b.sy), infEdgePaint);
      }
    }

    // Depth-sorted nodes (GPU-fast concentric neon halos — ZERO TextPainter, ZERO MaskFilter.blur!)
    final sorted = projected.values.toList()..sort((a, b) => b.$2.depth.compareTo(a.$2.depth));
    (_Node3D, ProjectedPoint)? frontHero;

    for (final entry in sorted) {
      final n = entry.$1;
      final p = entry.$2;
      final pos = Offset(p.sx, p.sy);
      final r = (n.isPlace ? 9.0 : 12.2) * p.scale;
      final alpha = p.scale.clamp(0.45, 1.0);

      hitTargetsOut.add((id: n.id, pos: pos, r: r, isEvent: !n.isInferred && !n.isPlace, label: n.label));
      if (!n.isInferred && !n.isPlace && (frontHero == null || p.scale > frontHero.$2.scale)) {
        frontHero = entry;
      }

      if (n.isInferred) {
        canvas.drawCircle(pos, r * 1.4, Paint()..color = HelixTokens.inferred.withValues(alpha: alpha * 0.12));
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..color = HelixTokens.inferred.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      } else if (n.isPlace) {
        canvas.drawCircle(pos, r, Paint()..color = HelixTokens.accent.withValues(alpha: alpha * 0.24));
        canvas.drawCircle(
          pos,
          r,
          Paint()
            ..color = HelixTokens.accent.withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      } else {
        final col = n.cancelled ? HelixTokens.conflict : HelixTokens.evidence;
        canvas.drawCircle(pos, r * 1.9, Paint()..color = col.withValues(alpha: alpha * 0.12));
        canvas.drawCircle(pos, r * 1.38, Paint()..color = col.withValues(alpha: alpha * 0.24));
        canvas.drawCircle(pos, r, Paint()..color = col.withValues(alpha: alpha));
        canvas.drawCircle(
          pos.translate(-r * 0.28, -r * 0.28),
          r * 0.26,
          Paint()..color = Colors.white.withValues(alpha: 0.68),
        );
      }
    }

    if (frontHero != null && frontHero.$1.label != _lastHeroReported) {
      _lastHeroReported = frontHero.$1.label;
      onFrontHeroChanged(frontHero.$1.label);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter old) =>
      old.isDark != isDark ||
      old.liteMode != liteMode ||
      old.events != events ||
      old.inferred != inferred ||
      old.places != places ||
      old.utcOffset != utcOffset;
}
