import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Compact pill badge used to label DIRECT EVIDENCE, AI-INFERRED, SYNTHETIC,
/// CONFLICT, or LOCAL AI items consistently across the app.
class LayerBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  const LayerBadge({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.icon,
  });

  factory LayerBadge.evidence() => const LayerBadge(
        label: 'DIRECT EVIDENCE',
        color: AppTheme.evidenceColor,
        background: AppTheme.evidenceTint,
        icon: Icons.verified_rounded,
      );

  factory LayerBadge.inferred() => const LayerBadge(
        label: 'AI-INFERRED',
        color: AppTheme.inferredColor,
        background: AppTheme.inferredTint,
        icon: Icons.auto_awesome_rounded,
      );

  factory LayerBadge.synthetic() => const LayerBadge(
        label: 'SYNTHETIC',
        color: AppTheme.syntheticColor,
        background: AppTheme.syntheticTint,
        icon: Icons.science_rounded,
      );

  factory LayerBadge.conflict() => const LayerBadge(
        label: 'CONFLICT',
        color: AppTheme.conflictColor,
        background: AppTheme.conflictTint,
        icon: Icons.warning_amber_rounded,
      );

  factory LayerBadge.localAi([String label = 'LOCAL AI']) => LayerBadge(
        label: label,
        color: AppTheme.localAiColor,
        background: AppTheme.localAiTint,
        icon: Icons.memory_rounded,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
