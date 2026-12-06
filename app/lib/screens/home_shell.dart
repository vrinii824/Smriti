import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/evaluator_mode.dart';
import '../state/lifecache_provider.dart';
import '../ui/theme/tokens.dart';
import '../ui/widgets/glow_background.dart';
import '../ui/widgets/smriti_emblem.dart';
import '../ui/widgets/spotlight_anchors.dart';
import 'ask_screen.dart';
import 'cinematic_intro_screen.dart';
import 'graph_screen.dart';
import 'timeline_screen.dart';
import 'vault_screen.dart';
import 'walkthrough_guide_sheet.dart';
import 'welcome_screen.dart';

/// Main 4-tab Smriti Shell: Story · Ask · Galaxy · Vault.
/// Uses IndexedStack + TickerMode so chat history survives tab switches and
/// off-screen 3D animations stay paused (zero idle GPU waste).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  bool _showLaunchCinema = false;
  final ValueNotifier<int> _galaxySheetSignal = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // On every real cold launch (when SQLite hasn't initialized synchronously),
    // play the signature 2.15s SmritiLaunchCinema awakening (2nd launch onwards)!
    if (!context.read<LifeCacheProvider>().initialized) {
      _showLaunchCinema = true;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _galaxySheetSignal.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (!mounted) return;
    if (appState == AppLifecycleState.paused) {
      context.read<LifeCacheProvider>().onAppPaused();
    } else if (appState == AppLifecycleState.resumed) {
      context.read<LifeCacheProvider>().onAppResumed();
    }
  }

  void _openGalaxyChecks() {
    setState(() => _tab = 2);
    _galaxySheetSignal.value = _galaxySheetSignal.value + 1;
  }

  void _syncWalkthroughTab(LifeCacheProvider state, int stepIdx) {
    final spec = kSmriti20Steps[stepIdx.clamp(0, kSmriti20Steps.length - 1)];
    if (_tab != spec.tabIndex) {
      setState(() => _tab = spec.tabIndex);
    }
    if (spec.openChecks) {
      _galaxySheetSignal.value = _galaxySheetSignal.value + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<LifeCacheProvider>();

    // Consume any cross-screen tab jump triggered by an `i` button or Live Demo "Try Live" CTA!
    final jumpedTab = state.consumeTabJump();
    if (jumpedTab != null && jumpedTab != _tab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _tab = jumpedTab);
      });
    }
    if (state.walkthroughActive) {
      final spec = kSmriti20Steps[state.walkthroughStep.clamp(0, kSmriti20Steps.length - 1)];
      if (spec.tabIndex != _tab) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncWalkthroughTab(state, state.walkthroughStep);
        });
      }
    }

    if (!state.initialized) {
      return SmritiLaunchCinema(
        key: const ValueKey('smriti_launch_cinema'),
        onFinished: () {
          if (mounted) setState(() => _showLaunchCinema = false);
        },
      );
    }

    if (!state.seenCinematicIntro) {
      return CinematicIntroScreen(
        liteMode: state.liteVisuals,
        onComplete: () {
          _showLaunchCinema = false;
          state.markCinematicIntroSeen();
        },
      );
    }

    if (_showLaunchCinema) {
      return SmritiLaunchCinema(
        key: const ValueKey('smriti_launch_cinema'),
        onFinished: () {
          if (mounted) setState(() => _showLaunchCinema = false);
        },
      );
    }

    if (state.locked) {
      return SmritiLockScreen(onUnlock: state.unlockApp);
    }

    if (!state.hasData) {
      return const WelcomeScreen();
    }

    final activeChecks = state.unresolvedCheckCount;
    final testedCount = state.testedEvalTopics.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final tabs = [
      TimelineScreen(
        onOpenChecks: _openGalaxyChecks,
        onOpenAsk: () => setState(() => _tab = 1),
      ),
      const AskScreen(),
      GraphScreen(openChecksSignal: _galaxySheetSignal),
      const VaultScreen(),
    ];

    return Stack(
      fit: StackFit.expand,
      children: [
        GlowBackground(
          liteMode: state.liteVisuals,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              titleSpacing: 12,
              title: GestureDetector(
                key: SpotlightAnchors.smritiBrand,
                onLongPress: kPlayStoreBuild
                ? null
                : () async {
                    await state.toggleEvaluationMode(!state.evaluationMode);
                    if (context.mounted && state.statusMessage != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(state.statusMessage!)),
                      );
                    }
                  },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SmritiEmblem(size: 28, showGlow: false),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'Smriti',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -0.4),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
              ),
              child: Padding(
                key: SpotlightAnchors.privacyEvalPill,
                padding: const EdgeInsets.only(right: 2),
                child: state.showEvaluatorChrome
                    ? InkWell(
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                        onTap: () => EvalCommandCenterSheet.show(
                          context,
                          onJumpToTab: (idx) => setState(() => _tab = idx),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: HelixTokens.inferred.withValues(alpha: isDark ? 0.22 : 0.14),
                            borderRadius: BorderRadius.circular(HelixTokens.rPill),
                            border: Border.all(color: HelixTokens.inferred.withValues(alpha: 0.7)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.science_rounded, size: 13, color: HelixTokens.inferred),
                              const SizedBox(width: 4),
                              Text(
                                'EVAL $testedCount/12',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? HelixTokens.inferredGlow : const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : InkWell(
                        borderRadius: BorderRadius.circular(HelixTokens.rPill),
                        onTap: () => setState(() => _tab = 3),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: HelixTokens.evidence.withValues(alpha: isDark ? 0.18 : 0.12),
                            borderRadius: BorderRadius.circular(HelixTokens.rPill),
                            border: Border.all(color: HelixTokens.evidence.withValues(alpha: 0.55)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.shield_rounded, size: 12.5, color: HelixTokens.evidenceGlow),
                              const SizedBox(width: 4),
                              Text(
                                'Offline · 0 KB',
                                style: TextStyle(
                                  fontSize: 10.8,
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? HelixTokens.evidenceGlow : HelixTokens.evidence,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: '20-Step Guided Tour',
              icon: const Icon(Icons.help_outline_rounded, size: 21),
              onPressed: () {
                HapticFeedback.selectionClick();
                WalkthroughGuideSheet.show(
                  context,
                  liteMode: state.liteVisuals,
                  onJumpToTab: (idx) => setState(() => _tab = idx),
                );
              },
            ),
            IconButton(
              key: SpotlightAnchors.themeToggle,
              visualDensity: VisualDensity.compact,
              tooltip: state.darkMode ? 'Switch to Daylight Mode' : 'Switch to Obsidian Mode',
              icon: Icon(
                state.darkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                size: 20,
                color: state.darkMode ? HelixTokens.inferredGlow : HelixTokens.accentIndigo,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                state.toggleDarkMode(!state.darkMode);
              },
            ),
          ],
        ),
        body: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < tabs.length; i++)
              TickerMode(
                enabled: _tab == i,
                child: tabs[i],
              ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            if (i != _tab) HapticFeedback.selectionClick();
            setState(() => _tab = i);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.auto_stories_outlined),
              selectedIcon: Icon(Icons.auto_stories_rounded, color: HelixTokens.accent),
              label: 'Story',
            ),
            const NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded, color: HelixTokens.accent),
              label: 'Ask',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: activeChecks > 0,
                backgroundColor: HelixTokens.conflict,
                label: Text('$activeChecks'),
                child: const Icon(Icons.hub_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: activeChecks > 0,
                backgroundColor: HelixTokens.conflict,
                label: Text('$activeChecks'),
                child: const Icon(Icons.hub_rounded, color: HelixTokens.accent),
              ),
              label: 'Galaxy',
            ),
            const NavigationDestination(
              icon: Icon(Icons.shield_outlined),
              selectedIcon: Icon(Icons.shield_rounded, color: HelixTokens.accent),
              label: 'Vault',
            ),
          ],
        ),
      ),
        ),
        if (state.walkthroughActive)
          AppWalkthroughOverlay(
            stepIndex: state.walkthroughStep,
            onSelectStep: (next) {
              state.setWalkthroughStep(next);
              _syncWalkthroughTab(state, next);
            },
            onClose: state.stopInteractiveWalkthrough,
          ),
      ],
    );
  }
}
