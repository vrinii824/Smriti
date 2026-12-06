import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Signature emblem for SMRITI — luminous 3D crystal prism jewel with
/// emerald/cyan orbital rings, falling back gracefully to a custom vector
/// prism if the asset is unavailable in isolated test harnesses.
class SmritiEmblem extends StatelessWidget {
  final double size;
  final bool showGlow;

  const SmritiEmblem({super.key, this.size = 36, this.showGlow = true});

  @override
  Widget build(BuildContext context) {
    final borderW = (size * 0.042).clamp(1.2, 2.8);
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (showGlow)
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: HelixTokens.accent.withValues(alpha: 0.36),
                      blurRadius: (size * 0.42).clamp(8.0, 32.0),
                      spreadRadius: size * 0.04,
                    ),
                    BoxShadow(
                      color: HelixTokens.evidence.withValues(alpha: 0.20),
                      blurRadius: (size * 0.28).clamp(6.0, 22.0),
                    ),
                  ],
                ),
              ),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF060B18),
                border: Border.all(
                  color: HelixTokens.accent.withValues(alpha: 0.55),
                  width: borderW,
                ),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/smriti_crystal_icon.png',
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => CustomPaint(
                    size: Size(size, size),
                    painter: _EmblemFallbackPainter(showGlow: showGlow),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmblemFallbackPainter extends CustomPainter {
  final bool showGlow;
  const _EmblemFallbackPainter({required this.showGlow});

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
              HelixTokens.accentIndigo.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.15)),
      );
    }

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

    final topFacet = Path()
      ..moveTo(c.dx, c.dy - pr)
      ..lineTo(c.dx + pr * 0.78, c.dy)
      ..lineTo(c.dx, c.dy - pr * 0.08)
      ..lineTo(c.dx - pr * 0.78, c.dy)
      ..close();
    canvas.drawPath(topFacet, Paint()..color = Colors.white.withValues(alpha: 0.28));

    const sparkAngle = -math.pi / 4;
    final sparkPos = Offset(
      c.dx + math.cos(sparkAngle) * r * 0.78,
      c.dy + math.sin(sparkAngle) * r * 0.78,
    );
    canvas.drawCircle(
      sparkPos,
      (size.width * 0.075).clamp(2.0, 6.0),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _EmblemFallbackPainter old) => old.showGlow != showGlow;
}
