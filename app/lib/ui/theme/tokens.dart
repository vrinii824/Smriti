import 'package:flutter/material.dart';

/// Design tokens for SMRITI (LifeCache 4.0) — Midnight Obsidian & Editorial Daylight.
class HelixTokens {
  // Midnight Obsidian dark surfaces
  static const Color bgVoid = Color(0xFF06080E);
  static const Color bgMid = Color(0xFF0C111E);
  static const Color bgSurface = Color(0xFF131B2E);
  static const Color bgGlass = Color(0xD910182B);
  static const Color bgGlassSubtle = Color(0x9910182B);
  static const Color borderGlass = Color(0x2E94A3B8);

  // Signature Prism + Semantic Proof Palette
  static const Color accent = Color(0xFF38BDF8); // Prism Cyan
  static const Color accentIndigo = Color(0xFF6366F1); // Memory Indigo
  static const Color accentDeep = Color(0xFF0284C7);
  static const Color evidence = Color(0xFF10B981); // Verified Emerald
  static const Color evidenceGlow = Color(0xFF34D399);
  static const Color inferred = Color(0xFFF59E0B); // Estimated Amber
  static const Color inferredGlow = Color(0xFFFBBF24);
  static const Color conflict = Color(0xFFF43F5E); // Reality-Check Rose
  static const Color synthetic = Color(0xFFA78BFA); // Evaluator Violet

  // High-contrast ink on dark glass
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color textMuted = Color(0xFF94A3B8);

  // Radii
  static const double rSm = 12;
  static const double rMd = 18;
  static const double rLg = 24;
  static const double rPill = 999;

  // 3D perspective constants
  static const double perspective = 0.0014;
  static const double maxTiltRad = 0.11;
  static const double focalLength = 520.0;

  // Motion tokens
  static const Duration motionFast = Duration(milliseconds: 200);
  static const Duration motionNormal = Duration(milliseconds: 320);
  static const Duration motionSlow = Duration(milliseconds: 450);
  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve easeInOut = Curves.easeInOutCubic;
}
