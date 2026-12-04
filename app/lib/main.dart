import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'state/lifecache_provider.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LifeCacheApp());
}

class LifeCacheApp extends StatelessWidget {
  final LifeCacheProvider? provider;
  const LifeCacheApp({super.key, this.provider});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LifeCacheProvider>(
      create: (_) {
        final p = provider ?? LifeCacheProvider();
        p.init();
        return p;
      },
      child: MaterialApp(
        title: 'LifeCache',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const HomeShell(),
      ),
    );
  }
}
