import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// AI-INFERRED ghost card.
///
/// Unmistakably different from [DepthCard]:
///  * Translucent hollow interior (never solid crystal glass).
///  * Crisp dashed amber wireframe outline.
///  * Subtle animated diagonal shimmer sweep (disabled in [liteMode] or reduce motion).
///  * Semantics label explicitly announces "AI-inferred".
class GhostCard extends StatefulWidget {
  final Widget child;
  final String semanticsLabel;
  final bool liteMode;
  final Color color;

  const GhostCard({
    super.key,
    required this.child,
    required this.semanticsLabel,
    this.liteMode = false,
    this.color = HelixTokens.inferred,
  });

  @override
  State<GhostCard> createState() => _GhostCardState();
}

class _GhostCardState extends State<GhostCard> with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
    if (!widget.liteMode) _shimmer.repeat();
  }

  @override
  void didUpdateWidget(covariant GhostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.liteMode && _shimmer.isAnimating) {
      _shimmer.stop();
    } else if (!widget.liteMode && !_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final lite = widget.liteMode || reduce;

    return Semantics(
      label: widget.semanticsLabel,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WireframeDashPainter(color: widget.color, radius: HelixTokens.rLg),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            child: Stack(
              children: [
                // Hollow translucent interior
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                // Subtle diagonal ghost shimmer sweep
                if (!lite)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _shimmer,
                        builder: (_, _) {
                          final x = -1.4 + _shimmer.value * 2.8;
                          return DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment(x - 0.35, -1),
                                end: Alignment(x + 0.35, 1),
                                colors: [
                                  Colors.transparent,
                                  widget.color.withValues(alpha: 0.12),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          );
                        },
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

class _WireframeDashPainter extends CustomPainter {
  final Color color;
  final double radius;
  const _WireframeDashPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final path = Path()..addRRect(rrect);
    const dash = 8.0;
    const gap = 5.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, (d + dash).clamp(0, metric.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WireframeDashPainter old) => old.color != color || old.radius != radius;
}
