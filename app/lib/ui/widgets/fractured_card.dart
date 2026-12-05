import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// CONFLICT fractured card.
///
/// Visibly "cracked" with a jagged red/amber fracture seam painted across the
/// top glass edge + subtle pulsing conflict beacon, while keeping text cleanly
/// readable (`>= 4.5:1` contrast) and safe on narrow 360dp screens.
class FracturedCard extends StatefulWidget {
  final Widget child;
  final String semanticsLabel;
  final bool overridden;
  final bool liteMode;
  final VoidCallback? onTap;

  const FracturedCard({
    super.key,
    required this.child,
    required this.semanticsLabel,
    this.overridden = false,
    this.liteMode = false,
    this.onTap,
  });

  @override
  State<FracturedCard> createState() => _FracturedCardState();
}

class _FracturedCardState extends State<FracturedCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
    if (!widget.liteMode && !widget.overridden) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant FracturedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldRun = !widget.liteMode && !widget.overridden;
    if (shouldRun && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldRun && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final lite = widget.liteMode || reduce;
    final accent = widget.overridden ? HelixTokens.accent : HelixTokens.conflict;

    return Semantics(
      label: widget.semanticsLabel,
      button: widget.onTap != null,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            gradient: LinearGradient(
              colors: isDark
                  ? [HelixTokens.bgGlass, accent.withValues(alpha: 0.14)]
                  : [Colors.white.withValues(alpha: 0.96), accent.withValues(alpha: 0.09)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: accent.withValues(alpha: 0.65), width: 1.4),
            boxShadow: lite
                ? null
                : [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            child: Stack(
              children: [
                // Jagged fracture crack seam across the glass
                if (!widget.overridden)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _FractureSeamPainter(color: accent),
                      ),
                    ),
                  ),
                // Pulsing conflict beacon in top-right corner
                if (!widget.overridden)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: IgnorePointer(
                      child: lite
                          ? _BeaconDot(color: accent, scale: 1.0)
                          : AnimatedBuilder(
                              animation: _pulse,
                              builder: (_, _) => _BeaconDot(
                                color: accent,
                                scale: 0.85 + 0.35 * math.sin(_pulse.value * math.pi),
                              ),
                            ),
                    ),
                  ),
                Padding(padding: const EdgeInsets.all(15), child: widget.child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BeaconDot extends StatelessWidget {
  final Color color;
  final double scale;
  const _BeaconDot({required this.color, required this.scale});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12 * scale,
      height: 12 * scale,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 10, spreadRadius: 2),
        ],
      ),
    );
  }
}

class _FractureSeamPainter extends CustomPainter {
  final Color color;
  const _FractureSeamPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // Paint a diagonal jagged fracture line across the upper-right glass seam
    final glow = Paint()
      ..color = HelixTokens.inferred.withValues(alpha: 0.35)
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final crack = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.miter;

    final p = Path()
      ..moveTo(size.width * 0.62, 0)
      ..lineTo(size.width * 0.68, size.height * 0.14)
      ..lineTo(size.width * 0.63, size.height * 0.25)
      ..lineTo(size.width * 0.74, size.height * 0.38)
      ..lineTo(size.width * 0.82, size.height * 0.34)
      ..lineTo(size.width, size.height * 0.46);

    canvas.drawPath(p, glow);
    canvas.drawPath(p, crack);
  }

  @override
  bool shouldRepaint(covariant _FractureSeamPainter old) => old.color != color;
}
