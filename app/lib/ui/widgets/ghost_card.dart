import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// AI-INFERRED ghost card.
///
/// Translucent hollow interior + crisp dashed amber wireframe + diagonal light
/// sheen, zero background CPU burn so scrolling and button taps stay instant.
class GhostCard extends StatelessWidget {
  final Widget child;
  final String semanticsLabel;
  final bool liteMode;
  final Color color;
  final VoidCallback? onTap;

  const GhostCard({
    super.key,
    required this.child,
    required this.semanticsLabel,
    this.liteMode = false,
    this.color = HelixTokens.inferred,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inner = Padding(padding: const EdgeInsets.all(15), child: child);
    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WireframeDashPainter(color: color, radius: HelixTokens.rLg),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.12),
                    color.withValues(alpha: 0.04),
                    color.withValues(alpha: 0.11),
                  ],
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: onTap != null ? InkWell(onTap: onTap, child: inner) : inner,
              ),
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
      ..color = color.withValues(alpha: 0.88)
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
