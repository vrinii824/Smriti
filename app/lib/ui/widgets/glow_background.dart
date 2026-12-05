import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// 3-layer cosmic-navy (Dark) / frosted pearl-sky (Light) background with soft
/// radial aurora glows and deterministic star/dust field inside [RepaintBoundary].
///
/// Static repaint-isolated backdrop = zero idle CPU burn so buttons & scrolling
/// stay instant at 60fps even on low-RAM Android emulators.
class GlowBackground extends StatelessWidget {
  final Widget child;
  final double parallaxOffset;
  final bool liteMode;

  const GlowBackground({
    super.key,
    required this.child,
    this.parallaxOffset = 0.0,
    this.liteMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final simplified = liteMode || reduceMotion;

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [HelixTokens.bgVoid, HelixTokens.bgMid, Color(0xFF071026)]
                    : const [Color(0xFFF0F6FF), Color(0xFFF8FAFC), Color(0xFFEFF6FF)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
        if (!simplified)
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _NebulaDustPainter(parallax: parallaxOffset, isDark: isDark),
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

class _NebulaDustPainter extends CustomPainter {
  final double parallax;
  final bool isDark;
  const _NebulaDustPainter({required this.parallax, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final pShift = (parallax * 14).clamp(-40.0, 40.0);
    final glowMul = isDark ? 1.0 : 0.72;

    final cyanCenter = Offset(size.width * 0.85, size.height * 0.14 - pShift * 0.5);
    canvas.drawCircle(
      cyanCenter,
      size.width * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.accent.withValues(alpha: 0.15 * glowMul), Colors.transparent],
        ).createShader(Rect.fromCircle(center: cyanCenter, radius: size.width * 0.55)),
    );

    final emCenter = Offset(size.width * 0.12, size.height * 0.55 - pShift);
    canvas.drawCircle(
      emCenter,
      size.width * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.evidence.withValues(alpha: 0.10 * glowMul), Colors.transparent],
        ).createShader(Rect.fromCircle(center: emCenter, radius: size.width * 0.48)),
    );

    final viCenter = Offset(size.width * 0.80, size.height * 0.88 - pShift * 1.4);
    canvas.drawCircle(
      viCenter,
      size.width * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.synthetic.withValues(alpha: 0.11 * glowMul), Colors.transparent],
        ).createShader(Rect.fromCircle(center: viCenter, radius: size.width * 0.45)),
    );

    final dot = Paint();
    for (var i = 0; i < 30; i++) {
      final seed = i * 1.6180339;
      final baseX = ((seed * 197.3) % 1.0) * size.width;
      final baseY = ((seed * 311.7) % 1.0) * size.height;
      final twinkle = 0.35 + 0.45 * (0.5 + 0.5 * math.sin(i * 1.7));
      final baseCol = isDark
          ? (i % 4 == 0 ? HelixTokens.accent : HelixTokens.textPrimary)
          : (i % 4 == 0 ? const Color(0xFF1D4ED8) : const Color(0xFF64748B));
      dot.color = baseCol.withValues(alpha: twinkle * (isDark ? 0.34 : 0.22));
      canvas.drawCircle(Offset(baseX, baseY), (i % 3 == 0) ? 1.6 : 1.0, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _NebulaDustPainter old) =>
      old.isDark != isDark || (old.parallax - parallax).abs() > 0.05;
}
