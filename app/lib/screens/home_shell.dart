import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/local_ai_service.dart';
import '../state/lifecache_provider.dart';
import '../theme/app_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/glow_background.dart';
import '../widgets/layer_badge.dart';
import 'ask_screen.dart';
import 'benchmark_screen.dart';
import 'cinematic_intro_screen.dart';
import 'conflicts_screen.dart';
import 'graph_screen.dart';
import 'insights_screen.dart';
import 'models_screen.dart';
import 'settings_screen.dart';
import 'timeline_screen.dart';
import 'welcome_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _screens = [
    TimelineScreen(),
    AskScreen(),
    ConflictsScreen(),
    GraphScreen(),
    BenchmarkScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();

    if (!state.initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (state.locked) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline_rounded, size: 56, color: AppTheme.primary),
                const SizedBox(height: 14),
                const Text('LifeCache Locked', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text('Authenticate to view your on-device timeline.', style: TextStyle(color: Color(0xFF64748B))),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: state.unlockApp,
                  icon: const Icon(Icons.fingerprint_rounded),
                  label: const Text('Unlock'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!state.seenCinematicIntro) {
      return CinematicIntroScreen(
        liteMode: state.liteVisuals,
        onComplete: state.markCinematicIntroSeen,
      );
    }

    if (!state.hasData) {
      return const WelcomeScreen();
    }

    final conflictCount = state.result?.conflicts.length ?? 0;
    final ai = context.watch<LocalAiProvider>();

    return GlowBackground(
      liteMode: state.liteVisuals,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          titleSpacing: 12,
          title: Row(
            children: [
              const Flexible(
                child: Text('LifeCache', overflow: TextOverflow.ellipsis),
              ),
              if (state.evaluationMode && state.hasSynthetic) ...[
                const SizedBox(width: 6),
                LayerBadge.synthetic(),
              ] else if (!state.evaluationMode) ...[
                const SizedBox(width: 6),
                const LayerBadge(
                  label: 'PRODUCTION',
                  color: HelixTokens.evidence,
                  background: Color(0x2610B981),
                  icon: Icons.sensors_rounded,
                ),
              ],
            ],
          ),
          actions: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: state.darkMode ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              icon: Icon(
                state.darkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                size: 20,
                color: state.darkMode ? HelixTokens.inferredGlow : const Color(0xFF1D4ED8),
              ),
              onPressed: () => state.toggleDarkMode(!state.darkMode),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Local engine',
              icon: Badge(
                isLabelVisible: ai.hasActiveModel,
                backgroundColor: HelixTokens.evidence,
                smallSize: 8,
                child: Icon(
                  Icons.memory_rounded,
                  size: 22,
                  color: ai.hasActiveModel ? HelixTokens.evidence : HelixTokens.accent,
                ),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ModelsScreen()),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Life Insights',
              icon: const Icon(Icons.insights_rounded, size: 22),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InsightsScreen()),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Privacy Shield & Data',
              icon: const Icon(Icons.shield_outlined, size: 22),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        ),
        body: _screens[_tab],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.timeline_outlined),
              selectedIcon: Icon(Icons.timeline_rounded, color: HelixTokens.accent),
              label: 'Timeline',
            ),
            const NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome_rounded, color: HelixTokens.accent),
              label: 'Ask',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: conflictCount > 0,
                label: Text('$conflictCount'),
                child: const Icon(Icons.gavel_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: conflictCount > 0,
                label: Text('$conflictCount'),
                child: const Icon(Icons.gavel_rounded, color: HelixTokens.accent),
              ),
              label: 'Conflicts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.hub_outlined),
              selectedIcon: Icon(Icons.hub_rounded, color: HelixTokens.accent),
              label: 'Graph',
            ),
            const NavigationDestination(
              icon: Icon(Icons.speed_outlined),
              selectedIcon: Icon(Icons.speed_rounded, color: HelixTokens.accent),
              label: 'Bench',
            ),
          ],
        ),
      ),
    );
  }
}
