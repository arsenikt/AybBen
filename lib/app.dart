import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';

class AybBenApp extends StatelessWidget {
  const AybBenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AybBen',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const HomeScreen(),
    );
  }
}
