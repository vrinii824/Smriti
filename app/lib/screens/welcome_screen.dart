import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/layer_badge.dart';

/// First-run onboarding screen. Lets a judge or user see a populated,
/// reconstructed timeline in one tap (<10 seconds), or import real device photos.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.primary, Color(0xFF0EA5E9)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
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
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                            Text(
                              'On-Device Experience Reconstruction',
                              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Turn scattered photos, messages, locations, and calendar plans into one trustworthy timeline.',
                    style: TextStyle(fontSize: 16, height: 1.45, color: Color(0xFF334155)),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              LayerBadge.evidence(),
                              const Text('vs', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                              LayerBadge.inferred(),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const _FeatureRow(
                            icon: Icons.verified_user_outlined,
                            title: 'Strict Evidence Separation',
                            body: 'Direct evidence and machine-inferred gaps are never mixed in storage or UI.',
                          ),
                          const SizedBox(height: 10),
                          const _FeatureRow(
                            icon: Icons.gavel_rounded,
                            title: 'Contradiction Detection',
                            body: 'Detects shifted schedules, cancellations, and GPS glitches with persistent overrides.',
                          ),
                          const SizedBox(height: 10),
                          const _FeatureRow(
                            icon: Icons.shield_outlined,
                            title: '100% On-Device & Local AI Ready',
                            body: 'Personal signals never leave your phone. Optional local GGUF models (<2 GB) run offline.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: state.loading ? null : () => state.loadDemoPersona(seed: 42),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Import Real Device Photos (EXIF)'),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Demo persona uses a deterministic SYNTHETIC dataset (student "Aarav", seed 42) so you can inspect every feature immediately without sharing personal data.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.4),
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
  final String title;
  final String body;
  const _FeatureRow({required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              const SizedBox(height: 2),
              Text(body, style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569), height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }
}
