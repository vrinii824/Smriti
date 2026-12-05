import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Three.js-inspired interactive 3D Double-Helix & Orbital Mesh rendered in
/// pure Flutter [CustomPainter] (zero WebView, zero INTERNET, 60fps).
///
/// Encodes LifeCache's core honesty visual language directly in 3D space:
///  * Strand A = glowing solid emerald spheres (DIRECT EVIDENCE)
///  * Strand B = hollow glowing amber rings (AI-INFERRED)
///  * Highlight nodes = pulsing coral-red beacons (CONFLICT)
///  * Tilted 3D cyan gyroscope rings + parallax depth starfield
///  * Finger-drag rotates the 3D camera in real time.
class Helix3DStage extends StatefulWidget {
  final double height;
  final bool liteMode;
  final bool interactive;

  const Helix3DStage({
    super.key,
    this.height = 190,
    this.liteMode = false,
    this.interactive = true,
  });

  @override
  State<Helix3DStage> createState() => _Helix3DStageState();
}

class _Helix3DStageState extends State<Helix3DStage> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  double _userYaw = 0.0;
  double _userPitch = 0.24;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    if (!widget.liteMode) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant Helix3DStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.liteMode && _ctrl.isAnimating) {
      _ctrl.stop();
    } else if (!widget.liteMode && !_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final animate = !widget.liteMode && !reduce;

    Widget stage = RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          final yaw = _userYaw + (animate ? _ctrl.value * math.pi * 2 : 0.45);
          return CustomPaint(
            size: Size(double.infinity, widget.height),
            painter: _Helix3DPainter(
              yaw: yaw,
              pitch: _userPitch,
              phase: _ctrl.value,
              isDark: isDark,
            ),
          );
        },
      ),
    );

    if (widget.interactive) {
      stage = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) {
          setState(() {
            _userYaw += d.delta.dx * 0.012;
            _userPitch = (_userPitch + d.delta.dy * 0.008).clamp(-0.75, 0.75);
          });
        },
        child: stage,
      );
    }

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        children: [
          stage,
          if (widget.interactive)
            Positioned(
              right: 10,
              bottom: 8,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: HelixTokens.accent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.threed_rotation_rounded, size: 13, color: HelixTokens.accent),
                      const SizedBox(width: 4),
                      Text(
                        'Drag 3D Helix',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Proj {
  final Offset pos;
  final double z;
  final double scale;
  final int kind;
  const _Proj(this.pos, this.z, this.scale, this.kind);
}

class _Helix3DPainter extends CustomPainter {
  final double yaw;
  final double pitch;
  final double phase;
  final bool isDark;

  const _Helix3DPainter({
    required this.yaw,
    required this.pitch,
    required this.phase,
    required this.isDark,
  });

  _Proj _project(double x, double y, double z, int kind, Offset c, double scaleBase) {
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cx = math.cos(pitch);
    final sx = math.sin(pitch);

    // Rotate Y then X
    final x1 = x * cy - z * sy;
    final z1 = x * sy + z * cy;
    final y2 = y * cx - z1 * sx;
    final z2 = y * sx + z1 * cx;

    const fov = 3.8;
    final s = fov / (fov - z2).clamp(1.2, 8.0);
    return _Proj(Offset(c.dx + x1 * scaleBase * s, c.dy + y2 * scaleBase * s), z2, s, kind);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final scaleBase = math.min(size.width * 0.24, size.height * 0.44);

    // Subtle cosmic glow backdrop
    final bgGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          HelixTokens.accent.withValues(alpha: isDark ? 0.22 : 0.14),
          HelixTokens.evidence.withValues(alpha: isDark ? 0.08 : 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.48));
    canvas.drawRect(Offset.zero & size, bgGlow);

    // Draw 2 tilted 3D orbital gyroscope rings
    _drawOrbitalRing(canvas, center, scaleBase, radius: 1.55, tiltX: 0.45, color: HelixTokens.accent.withValues(alpha: 0.28));
    _drawOrbitalRing(canvas, center, scaleBase, radius: 1.25, tiltX: -0.62, color: HelixTokens.evidence.withValues(alpha: 0.22));

    // Build Double-Helix vertices (horizontal ribbon along X-axis with 3D twist)
    const count = 16;
    final strandA = <_Proj>[];
    final strandB = <_Proj>[];
    final allNodes = <_Proj>[];

    for (var i = 0; i < count; i++) {
      final t = (i / (count - 1)) * 2.0 - 1.0; // -1..1
      final x = t * 1.65;
      final angle = t * math.pi * 2.2;
      const r = 0.56;

      final pA = _project(x, math.sin(angle) * r, math.cos(angle) * r, i == 10 ? 2 : 0, center, scaleBase);
      final pB = _project(x, math.sin(angle + math.pi) * r, math.cos(angle + math.pi) * r, 1, center, scaleBase);
      strandA.add(pA);
      strandB.add(pB);
      allNodes.add(pA);
      allNodes.add(pB);
    }

    // Parallax depth starfield
    for (var i = 0; i < 18; i++) {
      final a = i * 2.39996;
      final rad = 1.15 + (i % 4) * 0.24;
      final sy = ((i * 37) % 100) / 50.0 - 1.0;
      allNodes.add(_project(math.cos(a) * rad, sy * 0.9, math.sin(a) * rad, 3, center, scaleBase));
    }

    // Draw glowing cross-rungs between Strand A and Strand B
    for (var i = 0; i < count; i++) {
      final a = strandA[i];
      final b = strandB[i];
      final depthAlpha = (((a.z + b.z) * 0.25) + 0.55).clamp(0.14, 0.55);
      final rungPaint = Paint()
        ..color = (a.kind == 2 ? HelixTokens.conflict : HelixTokens.accent).withValues(alpha: depthAlpha)
        ..strokeWidth = 1.2 * ((a.scale + b.scale) / 2);
      canvas.drawLine(a.pos, b.pos, rungPaint);
    }

    // Draw continuous glowing backbone strands
    _drawStrand(canvas, strandA, HelixTokens.evidenceGlow);
    _drawStrand(canvas, strandB, HelixTokens.inferredGlow);

    // Painter's algorithm: sort nodes back-to-front by Z
    allNodes.sort((a, b) => a.z.compareTo(b.z));

    for (final n in allNodes) {
      if (n.kind == 3) {
        final starAlpha = (0.20 + (n.z + 1.5) * 0.16).clamp(0.12, 0.65);
        canvas.drawCircle(
          n.pos,
          1.4 * n.scale,
          Paint()..color = (isDark ? Colors.white : HelixTokens.accentDeep).withValues(alpha: starAlpha),
        );
        continue;
      }

      final radius = (n.kind == 2 ? 6.2 : 4.8) * n.scale;
      final color = switch (n.kind) {
        0 => HelixTokens.evidenceGlow,
        1 => HelixTokens.inferredGlow,
        _ => HelixTokens.conflict,
      };

      // Fast GPU-native neon halo (zero MaskFilter.blur raster stalls on emulators)
      canvas.drawCircle(
        n.pos,
        radius * 2.3,
        Paint()..color = color.withValues(alpha: (0.14 * n.scale).clamp(0.05, 0.22)),
      );
      canvas.drawCircle(
        n.pos,
        radius * 1.55,
        Paint()..color = color.withValues(alpha: (0.26 * n.scale).clamp(0.08, 0.38)),
      );

      if (n.kind == 1) {
        // AI-INFERRED = hollow wireframe ring
        canvas.drawCircle(
          n.pos,
          radius,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8 * n.scale,
        );
      } else {
        // DIRECT EVIDENCE / CONFLICT = solid glowing 3D orb + specular dot
        canvas.drawCircle(n.pos, radius, Paint()..color = color);
        canvas.drawCircle(
          n.pos.translate(-radius * 0.3, -radius * 0.3),
          radius * 0.32,
          Paint()..color = Colors.white.withValues(alpha: 0.78),
        );
      }
    }
  }

  void _drawStrand(Canvas canvas, List<_Proj> pts, Color color) {
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      final alpha = (0.35 + ((a.z + b.z) * 0.18)).clamp(0.18, 0.85);
      canvas.drawLine(
        a.pos,
        b.pos,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..strokeWidth = 2.0 * ((a.scale + b.scale) / 2)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawOrbitalRing(
    Canvas canvas,
    Offset center,
    double scaleBase, {
    required double radius,
    required double tiltX,
    required Color color,
  }) {
    final path = Path();
    const segs = 40;
    for (var i = 0; i <= segs; i++) {
      final a = (i / segs) * math.pi * 2;
      final rx = math.cos(a) * radius;
      final rz = math.sin(a) * radius;
      final ry = math.sin(a) * radius * math.sin(tiltX);
      final p = _project(rx, ry, rz * math.cos(tiltX), 3, center, scaleBase);
      if (i == 0) {
        path.moveTo(p.pos.dx, p.pos.dy);
      } else {
        path.lineTo(p.pos.dx, p.pos.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _Helix3DPainter old) =>
      old.yaw != yaw || old.pitch != pitch || old.phase != phase || old.isDark != isDark;
}
