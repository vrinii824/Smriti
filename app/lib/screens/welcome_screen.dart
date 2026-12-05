import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../ui/widgets/helix_3d_stage.dart';
import '../widgets/layer_badge.dart';
import '../widgets/tilt_3d_card.dart';
import 'walkthrough_guide_sheet.dart';

/// Premium 3D-layered first-run onboarding screen.
/// One tap on "Load Demo Persona (Instant)" populates the full timeline in <2s.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 3D Aurora Hero Card
                  Tilt3DCard(
                    glowColor: const Color(0xFF2563EB),
                    radius: 26,
                    padding: const EdgeInsets.all(22),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF0284C7)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1.2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF38BDF8), Color(0xFF2563EB)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.timeline_rounded, color: Colors.white, size: 30),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'LifeCache',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.8,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    'On-Device Experience OS',
                                    style: TextStyle(fontSize: 12.5, color: Color(0xFFBAE6FD), fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Helix3DStage(height: 148, liteMode: state.liteVisuals),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Turn scattered photos, messages, locations, and calendar plans into one trustworthy 3D-layered timeline.',
                          style: TextStyle(fontSize: 14, height: 1.45, color: Color(0xFFE2E8F0)),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            LayerBadge.evidence(),
                            const Text('vs', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                            LayerBadge.inferred(),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFBAE6FD),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => WalkthroughGuideSheet.show(context, liteMode: state.liteVisuals),
                              icon: const Icon(Icons.play_circle_outline_rounded, size: 17),
                              label: const Text('20-Step Guide', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Interactive 3D Feature Card
                  Tilt3DCard(
                    glowColor: AppTheme.evidenceColor,
                    radius: 22,
                    padding: const EdgeInsets.all(18),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FeatureRow(
                          icon: Icons.verified_user_outlined,
                          color: AppTheme.evidenceColor,
                          title: 'Strict Evidence Separation',
                          body: 'Direct evidence and machine-inferred gaps are never mixed in storage or UI.',
                        ),
                        SizedBox(height: 12),
                        _FeatureRow(
                          icon: Icons.gavel_rounded,
                          color: AppTheme.conflictColor,
                          title: 'Contradiction Detection',
                          body: 'Detects shifted schedules, cancellations, and GPS glitches with persistent overrides.',
                        ),
                        SizedBox(height: 12),
                        _FeatureRow(
                          icon: Icons.memory_rounded,
                          color: AppTheme.localAiColor,
                          title: '100% On-Device & Local AI (<2 GB)',
                          body: 'Personal signals never leave your phone. Download Light (469 MB) or Medium (1.04 GB) GGUF models offline.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // 3D Elevated Primary CTA
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1D4ED8), Color(0xFF0284C7)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1D4ED8).withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: FilledButton.icon(
                      onPressed: state.loading ? null : () => state.loadDemoPersona(seed: 42),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: state.loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.bolt_rounded),
                      label: const Text(
                        'Load Demo Persona (Instant)',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: state.loading ? null : () => state.startSevenDayTrip(day: 1),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.flight_takeoff_rounded),
                    label: const Text('Start 7-Day Goa & Hampi Trip (Day 1/7)'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: state.loading
                        ? null
                        : () async {
                            final res = await state.importDevicePhotos();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.message)));
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Import Real Device Photos (EXIF)'),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Demo persona uses a deterministic SYNTHETIC dataset (student "Aarav", seed 42) so you can inspect every feature immediately without sharing personal data.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  const _FeatureRow({required this.icon, required this.color, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 19, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: cs.onSurface)),
              const SizedBox(height: 2),
              Text(body, style: TextStyle(fontSize: 12.2, color: cs.onSurfaceVariant, height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }
}
