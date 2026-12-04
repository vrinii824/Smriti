import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/local_ai_service.dart';
import 'screens/home_shell.dart';
import 'state/lifecache_provider.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LifeCacheApp());
}

class LifeCacheApp extends StatelessWidget {
  final LifeCacheProvider? provider;
  final LocalAiProvider? aiProvider;
  const LifeCacheApp({super.key, this.provider, this.aiProvider});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LifeCacheProvider>(
          create: (_) {
            final p = provider ?? LifeCacheProvider();
            p.init();
            return p;
          },
        ),
        ChangeNotifierProvider<LocalAiProvider>(
          create: (_) {
            final ai = aiProvider ?? LocalAiProvider();
            ai.refreshInstalled();
            return ai;
          },
        ),
      ],
      child: Consumer<LifeCacheProvider>(
        builder: (_, state, _) => MaterialApp(
          title: 'LifeCache',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: state.darkMode ? ThemeMode.dark : ThemeMode.light,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
