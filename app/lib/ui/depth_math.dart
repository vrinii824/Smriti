/// Pure-Flutter 3D math utilities for the "Memory Helix" interface.
///
/// All perspective, tilt, tunnel-depth, and 3D orbit projection math lives in
/// this single small file so every transformation is easy to inspect and
/// defend in a viva — zero external 3D libraries, zero WebView, zero native code.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'theme/tokens.dart';

/// Classic pinhole perspective scale factor: objects farther away along +Z
/// shrink smoothly as `focal / (focal + z)`.
double perspectiveScale(double z, {double focal = HelixTokens.focalLength}) {
  final denom = focal + z;
  if (denom <= 40) return 1.5;
  return (focal / denom).clamp(0.45, 1.35);
}

/// Opacity falloff for cards receding into the 3D Time Tunnel.
/// `distance` is `|cardIndex - currentPage|`.
double tunnelOpacity(double distance) => (1.0 - distance * 0.32).clamp(0.22, 1.0);

/// Builds a 4x4 perspective transform matrix for interactive finger tilt and
/// Z-axis tunnel positioning.
Matrix4 tiltMatrix({
  required double rx,
  required double ry,
  double scale = 1.0,
  double translateY = 0.0,
  double perspective = HelixTokens.perspective,
}) {
  final m = Matrix4.identity()
    ..setEntry(3, 2, perspective)
    ..translateByDouble(0.0, translateY, 0.0, 1.0)
    ..rotateX(rx)
    ..rotateY(ry)
    ..scaleByDouble(scale, scale, 1.0, 1.0);
  return m;
}

/// Result of projecting a 3D point `(x, y, z)` onto a 2D canvas.
class ProjectedPoint {
  final double sx;
  final double sy;
  final double depth; // rotated Z (larger = farther from camera)
  final double scale;
  const ProjectedPoint(this.sx, this.sy, this.depth, this.scale);
}

/// Rotates `(x, y, z)` by `yaw` (around Y) and `pitch` (around X), then
/// projects onto 2D screen coordinates centered at `(cx, cy)`.
ProjectedPoint project3D(
  double x,
  double y,
  double z, {
  required double yaw,
  required double pitch,
  required double cx,
  required double cy,
  double focal = HelixTokens.focalLength,
}) {
  // 1. Rotate around Y axis (horizontal orbit)
  final cyaw = math.cos(yaw);
  final syaw = math.sin(yaw);
  final x1 = x * cyaw + z * syaw;
  final z1 = -x * syaw + z * cyaw;

  // 2. Rotate around X axis (vertical tilt)
  final cpitch = math.cos(pitch);
  final spitch = math.sin(pitch);
  final y2 = y * cpitch - z1 * spitch;
  final z2 = y * spitch + z1 * cpitch;

  // 3. Perspective projection
  final s = perspectiveScale(z2 + 240, focal: focal);
  return ProjectedPoint(cx + x1 * s, cy + y2 * s, z2, s);
}
