import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// 3-layer parallax cosmic-navy background with soft electric glows and a
/// subtle CustomPainter particle dust field.
///
/// Wrapped in [RepaintBoundary] so the static/slow backdrop never forces
/// foreground cards to repaint. Respects [liteMode] and system "reduce motion"
/// (`MediaQuery.disableAnimationsOf(context)`).
class GlowBackground extends StatefulWidget {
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
  State<GlowBackground> createState() => _GlowBackgroundState();
}

class _GlowBackgroundState extends State<GlowBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 26));
    if (!widget.liteMode) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant GlowBackground oldWidget) {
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final simplified = widget.liteMode || reduceMotion;

    return Stack(
      children: [
        // Layer 1: Deep cosmic navy gradient
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [HelixTokens.bgVoid, HelixTokens.bgMid, Color(0xFF071026)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),

        // Layer 2: Soft parallax nebula glows
        if (!simplified)
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, _) => CustomPaint(
                    painter: _NebulaDustPainter(
                      phase: _ctrl.value,
                      parallax: widget.parallaxOffset,
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Layer 3: Foreground app content
        widget.child,
      ],
    );
  }
}

class _NebulaDustPainter extends CustomPainter {
  final double phase;
  final double parallax;
  const _NebulaDustPainter({required this.phase, required this.parallax});

  @override
  void paint(Canvas canvas, Size size) {
    final pShift = (parallax * 14).clamp(-40.0, 40.0);

    // Top-right electric cyan glow
    final cyanCenter = Offset(size.width * 0.85, size.height * 0.14 - pShift * 0.5);
    canvas.drawCircle(
      cyanCenter,
      size.width * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.accent.withValues(alpha: 0.14), Colors.transparent],
        ).createShader(Rect.fromCircle(center: cyanCenter, radius: size.width * 0.55)),
    );

    // Mid-left emerald crystal glow
    final emCenter = Offset(size.width * 0.12, size.height * 0.55 - pShift);
    canvas.drawCircle(
      emCenter,
      size.width * 0.48,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.evidence.withValues(alpha: 0.09), Colors.transparent],
        ).createShader(Rect.fromCircle(center: emCenter, radius: size.width * 0.48)),
    );

    // Bottom-right violet glow
    final viCenter = Offset(size.width * 0.80, size.height * 0.88 - pShift * 1.4);
    canvas.drawCircle(
      viCenter,
      size.width * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: [HelixTokens.synthetic.withValues(alpha: 0.10), Colors.transparent],
        ).createShader(Rect.fromCircle(center: viCenter, radius: size.width * 0.45)),
    );

    // Deterministic lightweight particle/dust field (28 motes)
    final dot = Paint();
    for (var i = 0; i < 28; i++) {
      final seed = i * 1.6180339;
      final baseX = ((seed * 197.3) % 1.0) * size.width;
      final baseY = (((seed * 311.7) % 1.0) * size.height + phase * 36 * (0.4 + (i % 3) * 0.3)) % size.height;
      final twinkle = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(phase * 2 * math.pi + i));
      dot.color = (i % 4 == 0 ? HelixTokens.accent : HelixTokens.textPrimary).withValues(alpha: twinkle * 0.32);
      canvas.drawCircle(Offset(baseX, baseY), (i % 3 == 0) ? 1.6 : 1.0, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _NebulaDustPainter old) =>
      (old.phase - phase).abs() > 0.002 || (old.parallax - parallax).abs() > 0.05;
}
