import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 3D Z-Axis "Memory Helix" Time Tunnel built on a smooth native [ListView]
/// so every card stays 100% first-tap responsive while projecting clear
/// scroll-driven 3D perspective depth (scale, pitch, slight focused tilt,
/// distance opacity, and far-card depth-of-field blur).
class TimeTunnel extends StatefulWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index, bool isFocused) itemBuilder;
  final ValueChanged<double>? onScrollOffset;
  final ValueChanged<bool>? onScrollDirectionChanged;
  final bool liteMode;

  const TimeTunnel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.onScrollOffset,
    this.onScrollDirectionChanged,
    this.liteMode = false,
  });

  @override
  State<TimeTunnel> createState() => _TimeTunnelState();
}

class _TimeTunnelState extends State<TimeTunnel> {
  final ScrollController _ctrl = ScrollController();
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (!mounted) return;
    final offset = _ctrl.offset;
    final dir = _ctrl.position.userScrollDirection;
    if (offset <= 8 && _collapsed) {
      _collapsed = false;
      widget.onScrollDirectionChanged?.call(false);
    } else if (dir == ScrollDirection.reverse && offset > 36 && !_collapsed) {
      _collapsed = true;
      widget.onScrollDirectionChanged?.call(true);
    } else if (dir == ScrollDirection.forward && _collapsed) {
      _collapsed = false;
      widget.onScrollDirectionChanged?.call(false);
    }

    if (!widget.liteMode) {
      widget.onScrollOffset?.call(offset / 220.0);
      setState(() {});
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

    return ListView.separated(
      controller: _ctrl,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 112),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      itemCount: widget.itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (ctx, i) {
        if (lite) {
          return widget.itemBuilder(ctx, i, true);
        }
        const approxItemExtent = 190.0;
        final viewport = _ctrl.hasClients && _ctrl.position.viewportDimension > 0
            ? _ctrl.position.viewportDimension
            : 560.0;
        final scrollOffset = _ctrl.hasClients ? _ctrl.offset : 0.0;
        final itemCenter = i * approxItemExtent + approxItemExtent / 2;
        final viewCenter = scrollOffset + viewport * 0.34;
        final delta = ((itemCenter - viewCenter) / viewport).clamp(-1.3, 1.3);
        final dist = delta.abs();
        final isFocused = dist < 0.28;

        // Visible 3D Memory Helix perspective curve
        final scale = (1.0 - dist * 0.16).clamp(0.76, 1.0);
        final opacity = (1.0 - dist * 0.40).clamp(0.45, 1.0);
        final pitch = isFocused ? 0.025 : (-delta * 0.26).clamp(-0.34, 0.34);
        final yaw = isFocused ? -0.028 : (delta * 0.04).clamp(-0.06, 0.06);
        final blur = dist > 0.50 ? ((dist - 0.50) * 3.0).clamp(0.0, 2.0) : 0.0;

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0022)
          ..rotateX(pitch)
          ..rotateY(yaw)
          ..scaleByDouble(scale, scale, 1.0, 1.0);

        Widget card = widget.itemBuilder(ctx, i, isFocused);
        if (blur > 0.2) {
          card = ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: card,
          );
        }

        return Opacity(
          opacity: opacity,
          child: Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: card,
          ),
        );
      },
    );
  }
}
