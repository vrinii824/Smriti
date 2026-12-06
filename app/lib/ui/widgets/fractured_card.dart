import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Reality Check fractured card — zero `MaskFilter.blur`, isolated inside
/// `RepaintBoundary` so scrolling stays locked 120fps on OnePlus 10R.
class FracturedCard extends StatelessWidget {
  final Widget child;
  final String semanticsLabel;
  final bool overridden;
  final bool liteMode;
  final Color? accentColor;
  final VoidCallback? onTap;

  const FracturedCard({
    super.key,
    required this.child,
    required this.semanticsLabel,
    this.overridden = false,
    this.liteMode = false,
    this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = overridden ? HelixTokens.evidence : (accentColor ?? HelixTokens.conflict);

    final content = Stack(
      children: [
        if (!overridden)
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(
                child: CustomPaint(painter: _FractureSeamPainter(color: accent)),
              ),
            ),
          ),
        Padding(padding: const EdgeInsets.all(15), child: child),
      ],
    );

    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            gradient: LinearGradient(
              colors: isDark
                  ? [HelixTokens.bgGlass, accent.withValues(alpha: 0.14)]
                  : [Colors.white, accent.withValues(alpha: 0.08)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: accent.withValues(alpha: 0.62), width: 1.4),
            boxShadow: liteMode
                ? null
                : [
                    BoxShadow(
                      color: isDark ? accent.withValues(alpha: 0.14) : const Color(0xFF0F172A).withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(HelixTokens.rLg),
            clipBehavior: Clip.antiAlias,
            child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
          ),
        ),
      ),
    );
  }
}

class _FractureSeamPainter extends CustomPainter {
  final Color color;
  const _FractureSeamPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final softGlow = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..strokeWidth = 4.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final crack = Paint()
      ..color = color.withValues(alpha: 0.80)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.miter;

    final p = Path()
      ..moveTo(size.width * 0.62, 0)
      ..lineTo(size.width * 0.68, size.height * 0.14)
      ..lineTo(size.width * 0.63, size.height * 0.25)
      ..lineTo(size.width * 0.74, size.height * 0.38)
      ..lineTo(size.width * 0.82, size.height * 0.34)
      ..lineTo(size.width, size.height * 0.46);

    canvas.drawPath(p, softGlow);
    canvas.drawPath(p, crack);
  }

  @override
  bool shouldRepaint(covariant _FractureSeamPainter old) => old.color != color;
}
