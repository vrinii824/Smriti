import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/glow_background.dart';
import '../ui/widgets/helix_3d_stage.dart';
import '../ui/widgets/smriti_emblem.dart';

/// Zero-friction Consumer Welcome screen — 1 Hero CTA to sync your real phone
/// and 1 crisp interactive Demo Story selector (Presentation Day | 7-Day Trip).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _pickTrip = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GlowBackground(
      liteMode: state.liteVisuals,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const SmritiEmblem(size: 40),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'S M R I T I',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.2,
                                  color: cs.onSurface,
                                ),
                              ),
                              Text(
                                'Your Second Memory',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.primary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: state.darkMode ? 'Light Mode' : 'Dark Mode',
                          onPressed: () => state.toggleDarkMode(!state.darkMode),
                          icon: Icon(
                            state.darkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                            color: state.darkMode ? HelixTokens.inferredGlow : HelixTokens.accentIndigo,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Interactive 3D Helix Centerpiece
                    Helix3DStage(height: 192, liteMode: state.liteVisuals),
                    const SizedBox(height: 18),

                    Text(
                      'Live it once.\nRecall what really happened.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.7,
                        height: 1.15,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Your phone already holds your photos, calendar, voice notes & places across 8 scattered apps. Smriti weaves them privately on-device — keeping real facts cleanly apart from estimates.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 22),

                    // Primary Hero CTA: Sync Real Phone
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 54),
                        backgroundColor: HelixTokens.accent,
                        foregroundColor: HelixTokens.bgVoid,
                      ),
                      onPressed: state.loading
                          ? null
                          : () async {
                              await state.syncRealPhoneSignals();
                              if (!state.hasData) {
                                await state.loadPresentationStory();
                              }
                            },
                      icon: state.loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: HelixTokens.bgVoid),
                            )
                          : const Icon(Icons.auto_awesome_rounded),
                      label: Text(
                        state.loading ? 'Weaving Your Story...' : 'Sync My Real Phone',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Clean 2-pill Demo Story selector + 1 Secondary CTA (zero wrapped orphans!)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? HelixTokens.bgGlassSubtle : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _storyPill(
                                  label: 'Presentation Day',
                                  icon: Icons.school_rounded,
                                  selected: !_pickTrip,
                                  onTap: () => setState(() => _pickTrip = false),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _storyPill(
                                  label: '7-Day Goa Trip',
                                  icon: Icons.flight_takeoff_rounded,
                                  selected: _pickTrip,
                                  onTap: () => setState(() => _pickTrip = true),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 46),
                              side: BorderSide(color: HelixTokens.evidence.withValues(alpha: 0.55)),
                            ),
                            onPressed: state.loading
                                ? null
                                : () => _pickTrip
                                    ? state.startSevenDayTrip(day: 1)
                                    : state.loadPresentationStory(),
                            icon: Icon(
                              _pickTrip ? Icons.flight_takeoff_rounded : Icons.play_arrow_rounded,
                              color: HelixTokens.evidenceGlow,
                              size: 19,
                            ),
                            label: Text(
                              'Explore Demo Story',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: cs.onSurface),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Quick Cinema Story + 20-Step Live App Walkthrough Launchers
                    Row(
                      children: [
                        Expanded(
                          child: TextButton.icon(
                            onPressed: state.replayCinematicIntro,
                            icon: const Icon(Icons.movie_filter_rounded, size: 17, color: HelixTokens.accent),
                            label: const Text(
                              'Cinema Story',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            onPressed: state.loading ? null : () => state.startInteractiveWalkthrough(),
                            icon: const Icon(Icons.explore_rounded, size: 17, color: HelixTokens.evidenceGlow),
                            label: const Text(
                              '20-Step Tour',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _storyPill({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? HelixTokens.evidence.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? HelixTokens.evidence.withValues(alpha: 0.65) : cs.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: selected ? HelixTokens.evidenceGlow : cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? cs.onSurface : cs.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
