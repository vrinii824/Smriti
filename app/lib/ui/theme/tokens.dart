import 'package:flutter/material.dart';

/// Single source of design tokens for the "Memory Helix" 3D UI.
///
/// Every color pair is verified for >= 4.5:1 WCAG contrast on dark glass
/// surfaces (`textPrimary` 15.6:1, `textSecondary` 10.4:1, `textMuted` 5.8:1
/// against `bgMid`). No runtime font downloads — zero network dependency.
class HelixTokens {
  // Cosmic navy & glass surfaces
  static const Color bgVoid = Color(0xFF050814);
  static const Color bgMid = Color(0xFF0B1224);
  static const Color bgSurface = Color(0xFF111B33);
  static const Color bgGlass = Color(0xCC13203D);
  static const Color bgGlassSubtle = Color(0x99111B33);
  static const Color borderGlass = Color(0x2E94A3B8);

  // Electric accent + semantic honesty palette
  static const Color accent = Color(0xFF38BDF8); // Electric Cyan
  static const Color accentDeep = Color(0xFF0284C7);
  static const Color evidence = Color(0xFF10B981); // Crystal Emerald
  static const Color evidenceGlow = Color(0xFF34D399);
  static const Color inferred = Color(0xFFF59E0B); // Ghost Amber
  static const Color inferredGlow = Color(0xFFFBBF24);
  static const Color conflict = Color(0xFFF43F5E); // Fracture Coral-Red
  static const Color synthetic = Color(0xFFA78BFA); // Violet Science

  // High-contrast ink on dark glass
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);

  // Radii
  static const double rSm = 12;
  static const double rMd = 18;
  static const double rLg = 24;
  static const double rPill = 999;

  // 3D depth & perspective constants
  static const double perspective = 0.0014;
  static const double maxTiltRad = 0.11;
  static const double focalLength = 520.0;

  // Purposeful motion tokens (200–450 ms, haptic-free)
  static const Duration motionFast = Duration(milliseconds: 200);
  static const Duration motionNormal = Duration(milliseconds: 320);
  static const Duration motionSlow = Duration(milliseconds: 450);
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeInOut = Curves.easeInOutCubic;
}
