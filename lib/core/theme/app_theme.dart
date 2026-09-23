import 'package:flutter/material.dart';

/// Warm "Yerevan at golden hour" palette: apricot, pomegranate, tuff stone, dusk plum.
abstract final class AppColors {
  static const plumDeep = Color(0xFF1E1230);
  static const plum = Color(0xFF3A2352);
  static const dusk = Color(0xFF5B3A6E);
  static const apricot = Color(0xFFF59E4C);
  static const apricotLight = Color(0xFFFFC98B);
  static const pomegranate = Color(0xFFC8323C);
  static const gold = Color(0xFFF7C948);
  static const goldDeep = Color(0xFFD4962A);
  static const tuff = Color(0xFFD9A38C);
  static const tuffLight = Color(0xFFF3D9C8);
  static const sky = Color(0xFF7FB7D9);
  static const mint = Color(0xFF3CCB7F);
  static const mintDeep = Color(0xFF1F9A5A);
  static const danger = Color(0xFFE5484D);
  static const ice = Color(0xFF8BE3FF);
  static const cream = Color(0xFFFFF6EA);
}

/// Named gradients reused by placeholders, buttons and cards.
abstract final class AppGradients {
  static const sunset = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF3A2352), Color(0xFFB4506A), Color(0xFFF59E4C), Color(0xFFFFD8A0)],
    stops: [0, .45, .78, 1],
  );
  static const dusk = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1E1230), Color(0xFF4B2C66), Color(0xFF9A4F7C), Color(0xFFE39A6D)],
    stops: [0, .4, .75, 1],
  );
  static const morning = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF5E8FBF), Color(0xFF9CC3DE), Color(0xFFF3D9C8), Color(0xFFF7B77A)],
    stops: [0, .4, .75, 1],
  );
  static const night = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF120B22), Color(0xFF2E1B47), Color(0xFF6B2F4F), Color(0xFFC8663C)],
    stops: [0, .45, .8, 1],
  );
  static const gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE08A), Color(0xFFF7C948), Color(0xFFD4962A)],
  );
  static const mint = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF5BE39A), Color(0xFF1F9A5A)],
  );
  static const red = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFF6B6B), Color(0xFFB8232E)],
  );
  static const card = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF6EA), Color(0xFFF3D9C8)],
  );

  static LinearGradient byName(String? name) => switch (name) {
    'dusk' => dusk,
    'morning' => morning,
    'night' => night,
    _ => sunset,
  };
}

abstract final class AppTheme {
  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.apricot,
        brightness: Brightness.dark,
        primary: AppColors.apricot,
        secondary: AppColors.gold,
        error: AppColors.danger,
        surface: AppColors.plum,
      ),
      scaffoldBackgroundColor: AppColors.plumDeep,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: AppColors.cream, displayColor: AppColors.cream),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}

/// Text shadow that keeps captions readable on top of busy 3D backgrounds.
const kTextShadow = [Shadow(color: Color(0xAA000000), blurRadius: 8, offset: Offset(0, 2))];
