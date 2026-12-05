import 'package:flutter/material.dart';

import '../depth_math.dart';

/// 3D Z-Axis Time Tunnel built on a smooth native [ListView.builder] so every
/// card is 100% tappable, never clipped, and scrolls effortlessly at 60fps
/// while applying perspective depth scale & gentle pitch along the scroll axis.
class TimeTunnel extends StatefulWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index, bool isFocused) itemBuilder;
  final ValueChanged<double>? onScrollOffset;
  final bool liteMode;

  const TimeTunnel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.onScrollOffset,
    this.liteMode = false,
  });

  @override
  State<TimeTunnel> createState() => _TimeTunnelState();
}

class _TimeTunnelState extends State<TimeTunnel> {
  final ScrollController _ctrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (!mounted || widget.liteMode) return;
    widget.onScrollOffset?.call(_ctrl.offset / 220.0);
    setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onScroll);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final lite = widget.liteMode || reduce;

    return ListView.separated(
      controller: _ctrl,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
      physics: const BouncingScrollPhysics(),
      itemCount: widget.itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (ctx, i) {
        if (lite || !_ctrl.hasClients) {
          return widget.itemBuilder(ctx, i, true);
        }
        // Approximate item position relative to viewport center for smooth 3D depth
        const approxItemExtent = 185.0;
        final viewport = _ctrl.position.viewportDimension;
        final itemCenter = i * approxItemExtent + approxItemExtent / 2;
        final viewCenter = _ctrl.offset + viewport * 0.42;
        final delta = ((itemCenter - viewCenter) / viewport).clamp(-1.2, 1.2);
        final dist = delta.abs();
        final scale = perspectiveScale(dist * 70.0);
        final opacity = (1.0 - dist * 0.22).clamp(0.55, 1.0);
        final pitch = (-delta * 0.08).clamp(-0.14, 0.14);

        return Opacity(
          opacity: opacity,
          child: Transform(
            alignment: Alignment.center,
            transform: tiltMatrix(rx: pitch, ry: 0, scale: scale),
            child: widget.itemBuilder(ctx, i, dist < 0.35),
          ),
        );
      },
    );
  }
}
