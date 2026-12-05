import 'package:flutter/material.dart';

/// Interactive 3D perspective-tilt card using [Listener] (never steals taps or
/// scroll drags from child buttons like Download / Override / ListView).
class Tilt3DCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? glowColor;
  final Gradient? gradient;
  final Color? backgroundColor;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Border? border;

  const Tilt3DCard({
    super.key,
    required this.child,
    this.onTap,
    this.glowColor,
    this.gradient,
    this.backgroundColor,
    this.radius = 20,
    this.padding = const EdgeInsets.all(16),
    this.border,
  });

  @override
  State<Tilt3DCard> createState() => _Tilt3DCardState();
}

class _Tilt3DCardState extends State<Tilt3DCard> {
  double _rx = 0;
  double _ry = 0;
  bool _pressed = false;

  void _updateTilt(Offset local, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final dx = ((local.dx / size.width) - 0.5) * 2;
    final dy = ((local.dy / size.height) - 0.5) * 2;
    setState(() {
      _ry = dx * 0.06;
      _rx = -dy * 0.06;
      _pressed = true;
    });
  }

  void _reset() {
    if (_rx == 0 && _ry == 0 && !_pressed) return;
    setState(() {
      _rx = 0;
      _ry = 0;
      _pressed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final glow = widget.glowColor ?? cs.primary;
    final bg = widget.backgroundColor ?? (isDark ? const Color(0xFF162033) : Colors.white);

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateX(_rx)
      ..rotateY(_ry)
      ..scaleByDouble(_pressed ? 0.99 : 1.0, _pressed ? 0.99 : 1.0, 1.0, 1.0);

    final content = Stack(
      children: [
        Positioned(
          top: -36,
          left: -24,
          child: IgnorePointer(
            child: Container(
              width: 140,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: isDark ? 0.08 : 0.45),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(padding: widget.padding, child: widget.child),
      ],
    );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null) _updateTilt(box.globalToLocal(e.position), box.size);
      },
      onPointerUp: (_) => _reset(),
      onPointerCancel: (_) => _reset(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        transform: matrix,
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.gradient == null ? bg : null,
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.border ??
              Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.12) : glow.withValues(alpha: 0.18),
                width: 1.2,
              ),
          boxShadow: [
            BoxShadow(
              color: glow.withValues(alpha: isDark ? 0.22 : 0.12),
              blurRadius: 18,
              offset: Offset(_ry * 28, _pressed ? 4 : 8),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(widget.radius),
          clipBehavior: Clip.antiAlias,
          child: widget.onTap != null
              ? InkWell(onTap: widget.onTap, child: content)
              : content,
        ),
      ),
    );
  }
}
