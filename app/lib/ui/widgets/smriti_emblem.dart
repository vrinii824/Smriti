import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Signature geometric emblem for SMRITI — glowing faceted crystal prism lens
/// symbolizing scattered light signals converging into one verified truth.
class SmritiEmblem extends StatelessWidget {
  final double size;
  final bool showGlow;

  const SmritiEmblem({super.key, this.size = 36, this.showGlow = true});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _EmblemPainter(showGlow: showGlow)),
      ),
    );
  }
}

class _EmblemPainter extends CustomPainter {
  final bool showGlow;
  const _EmblemPainter({required this.showGlow});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.46;

    if (showGlow) {
      canvas.drawCircle(
        c,
        r * 1.15,
        Paint()
          ..shader = RadialGradient(
            colors: [
              HelixTokens.accent.withValues(alpha: 0.36),
              HelixTokens.accentIndigo.withValues(alpha: 0.12),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.15)),
      );
    }

    // Outer obsidian badge ring
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF0E172B), Color(0xFF1A2542)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.045).clamp(1.2, 3.0)
        ..shader = const SweepGradient(
          colors: [
            HelixTokens.accent,
            HelixTokens.evidence,
            HelixTokens.inferred,
            HelixTokens.accentIndigo,
            HelixTokens.accent,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Inner diamond crystal prism
    final pr = r * 0.56;
    final diamond = Path()
      ..moveTo(c.dx, c.dy - pr)
      ..lineTo(c.dx + pr * 0.78, c.dy)
      ..lineTo(c.dx, c.dy + pr)
      ..lineTo(c.dx - pr * 0.78, c.dy)
      ..close();

    canvas.drawPath(
      diamond,
      Paint()
        ..shader = const LinearGradient(
          colors: [HelixTokens.accent, HelixTokens.accentIndigo, HelixTokens.evidence],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: c, radius: pr)),
    );

    // Specular inner facet
    final topFacet = Path()
      ..moveTo(c.dx, c.dy - pr)
      ..lineTo(c.dx + pr * 0.78, c.dy)
      ..lineTo(c.dx, c.dy - pr * 0.08)
      ..lineTo(c.dx - pr * 0.78, c.dy)
      ..close();
    canvas.drawPath(topFacet, Paint()..color = Colors.white.withValues(alpha: 0.28));

    // Orbiting memory spark dot
    final sparkAngle = -math.pi / 4;
    final sparkPos = Offset(c.dx + math.cos(sparkAngle) * r * 0.78, c.dy + math.sin(sparkAngle) * r * 0.78);
    canvas.drawCircle(sparkPos, (size.width * 0.075).clamp(2.0, 6.0), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _EmblemPainter old) => old.showGlow != showGlow;
}
