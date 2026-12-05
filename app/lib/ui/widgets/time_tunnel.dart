import 'package:flutter/material.dart';

import '../depth_math.dart';

/// 3D Z-Axis Time Tunnel.
///
/// Events are laid out in depth perspective along the vertical scroll axis:
/// scrolling moves the camera through time; cards farther from center shrink,
/// dim, and pitch in perspective while the focused card is sharp and interactive.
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
  late final PageController _ctrl;
  double _page = 0.0;

  @override
  void initState() {
    super.initState();
    _ctrl = PageController(viewportFraction: 0.48);
    _ctrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_ctrl.hasClients) return;
    final p = _ctrl.page ?? 0.0;
    if ((p - _page).abs() > 0.005) {
      setState(() => _page = p);
      widget.onScrollOffset?.call(p);
    }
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

    if (lite) {
      // Clean flat list when Lite visuals or Reduce Motion is active
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: widget.itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (ctx, i) => widget.itemBuilder(ctx, i, true),
      );
    }

    return PageView.builder(
      controller: _ctrl,
      scrollDirection: Axis.vertical,
      padEnds: true,
      physics: const BouncingScrollPhysics(),
      itemCount: widget.itemCount,
      itemBuilder: (ctx, i) {
        final delta = i - _page; // 0 = focused center
        final dist = delta.abs();
        final isFocused = dist < 0.42;
        final scale = perspectiveScale(dist * 130.0);
        final opacity = tunnelOpacity(dist);
        final pitch = (-delta * 0.14).clamp(-0.32, 0.32);

        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Opacity(
              opacity: opacity,
              child: Transform(
                alignment: Alignment.center,
                transform: tiltMatrix(
                  rx: pitch,
                  ry: 0,
                  scale: scale,
                  translateY: delta * -10.0,
                ),
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: widget.itemBuilder(ctx, i, isFocused),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
