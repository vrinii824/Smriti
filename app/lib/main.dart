import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/local_ai_service.dart';
import 'screens/home_shell.dart';
import 'state/lifecache_provider.dart';
import 'theme/app_theme.dart';
import 'ui/theme/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LifeCacheApp());
}

class LifeCacheApp extends StatefulWidget {
  final LifeCacheProvider? provider;
  final LocalAiProvider? aiProvider;
  const LifeCacheApp({super.key, this.provider, this.aiProvider});

  @override
  State<LifeCacheApp> createState() => _LifeCacheAppState();
}

class _LifeCacheAppState extends State<LifeCacheApp> {
  late final LifeCacheProvider _provider;
  late final LocalAiProvider _aiProvider;
  int _slowStreak = 0;

  @override
  void initState() {
    super.initState();
    _provider = widget.provider ?? LifeCacheProvider();
    _aiProvider = widget.aiProvider ?? LocalAiProvider();
    _provider.init();
    _aiProvider.refreshInstalled();

    // Auto-enable Lite visuals if frame times stay poor (> 65 ms for 12 frames).
    WidgetsBinding.instance.addTimingsCallback(_onFrameTimings);
  }

  void _onFrameTimings(List<dynamic> timings) {
    if (_provider.liteVisuals) return;
    for (final t in timings) {
      final totalMs = (t.totalSpan as Duration).inMilliseconds;
      if (totalMs > 65) {
        _slowStreak++;
        if (_slowStreak >= 12) {
          _provider.toggleLiteVisuals(true);
          break;
        }
      } else {
        _slowStreak = 0;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_onFrameTimings);
    if (widget.provider == null) _provider.dispose();
    if (widget.aiProvider == null) _aiProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LifeCacheProvider>.value(value: _provider),
        ChangeNotifierProvider<LocalAiProvider>.value(value: _aiProvider),
      ],
      child: Consumer<LifeCacheProvider>(
        builder: (_, state, _) => MaterialApp(
          title: 'LifeCache',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: HelixTheme.dark(),
          themeMode: state.darkMode ? ThemeMode.dark : ThemeMode.light,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
