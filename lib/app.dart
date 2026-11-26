import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/phone_frame.dart';
import 'features/home/home_screen.dart';
import 'features/meta/player_state.dart';

class AybBenApp extends ConsumerStatefulWidget {
  const AybBenApp({super.key});

  @override
  ConsumerState<AybBenApp> createState() => _AybBenAppState();
}

class _AybBenAppState extends ConsumerState<AybBenApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (locales != null) ref.read(deviceLocalesProvider.notifier).state = locales;
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(langProvider);
    final mode = ref.watch(playerProvider.select((p) => p.themeMode));
    return MaterialApp(
      // A new language rebuilds every screen from the top.
      key: ValueKey(lang),
      title: 'AybBen',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const AppScrollBehavior(),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      // Status bar icons follow the theme: every screen draws its own art behind them.
      builder:
          (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: (context.pal.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
              statusBarColor: Colors.transparent,
            ),
            child: PhoneFrame(child: child!),
          ),
      home: const HomeScreen(),
    );
  }
}
