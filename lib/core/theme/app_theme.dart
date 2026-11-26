import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Warm "Yerevan at golden hour" palette: apricot, pomegranate, tuff stone, dusk plum.
///
/// These are brand constants: fills, art accents and the colours of "physical" game pieces
/// (cream cards, gold buttons). Text and surfaces that must follow the light/dark theme take
/// their colour from [AppPalette] (`context.pal`).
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

  /// Ink for text on cream game cards in both themes.
  static const ink = Color(0xFF2A1838);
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

/// Theme-dependent colours: surfaces, text and the washes that keep text readable over the 3D art.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.scaffold,
    required this.surface,
    required this.surfaceMuted,
    required this.glass,
    required this.glassStrong,
    required this.sheet,
    required this.outline,
    required this.outlineStrong,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.accent,
    required this.accentWarm,
    required this.success,
    required this.danger,
    required this.track,
    required this.scrim,
    required this.shadow,
    required this.textShadow,
  });

  final bool isDark;

  /// Page colour behind everything.
  final Color scaffold;

  /// Solid cards and tiles.
  final Color surface;

  /// A tile inside a card, chips, empty slots.
  final Color surfaceMuted;

  /// Translucent pill or panel over art (HUD, badges).
  final Color glass;

  /// Translucent panel that carries running text over art.
  final Color glassStrong;

  /// Bottom sheets and dialogs.
  final Color sheet;

  final Color outline;
  final Color outlineStrong;

  final Color text;
  final Color textMuted;
  final Color textFaint;

  /// Headings and highlights as text: gold on dark, deep amber on light.
  final Color accent;

  /// Translations and warm highlights as text.
  final Color accentWarm;

  /// "Done / right" as text.
  final Color success;
  final Color danger;

  /// Empty part of progress bars and rings.
  final Color track;

  /// Base colour of the washes laid over background art.
  final Color scrim;
  final Color shadow;

  /// Keeps text readable where it sits on art: a dark drop shadow, or a light halo in the light theme.
  final List<Shadow> textShadow;

  static const dark = AppPalette(
    isDark: true,
    scaffold: AppColors.plumDeep,
    surface: Color(0xFF2F1D46),
    surfaceMuted: Color(0xFF3B2656),
    glass: Color(0xA61E1230),
    glassStrong: Color(0xD91E1230),
    sheet: Color(0xFF2F1D46),
    outline: Color(0x24FFFFFF),
    outlineStrong: Color(0x4DFFFFFF),
    text: AppColors.cream,
    textMuted: Color(0xFFF0DCCD),
    textFaint: Color(0xB3FFF6EA),
    accent: AppColors.gold,
    accentWarm: AppColors.apricotLight,
    success: AppColors.mint,
    danger: Color(0xFFFF6B6B),
    track: Color(0x2EFFFFFF),
    scrim: AppColors.plumDeep,
    shadow: Color(0x73000000),
    textShadow: [Shadow(color: Color(0xCC000000), blurRadius: 8, offset: Offset(0, 2))],
  );

  static const light = AppPalette(
    isDark: false,
    scaffold: Color(0xFFFBF3EA),
    surface: Color(0xFFFFFCF8),
    surfaceMuted: Color(0xFFF4E8DC),
    glass: Color(0xC7FFF8F0),
    glassStrong: Color(0xEBFFF8F0),
    sheet: Color(0xFFFFF8F0),
    outline: Color(0x243A2352),
    outlineStrong: Color(0x473A2352),
    text: AppColors.ink,
    textMuted: Color(0xFF5B4666),
    textFaint: Color(0xFF7D6B85),
    accent: Color(0xFFA85F0C),
    accentWarm: Color(0xFFB9431A),
    success: Color(0xFF16804A),
    danger: Color(0xFFC62F36),
    track: Color(0x1F3A2352),
    scrim: Color(0xFFFBF3EA),
    shadow: Color(0x333A2352),
    textShadow: [Shadow(color: Color(0xF2FFF8F0), blurRadius: 10)],
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      isDark: t < .5 ? isDark : other.isDark,
      scaffold: c(scaffold, other.scaffold),
      surface: c(surface, other.surface),
      surfaceMuted: c(surfaceMuted, other.surfaceMuted),
      glass: c(glass, other.glass),
      glassStrong: c(glassStrong, other.glassStrong),
      sheet: c(sheet, other.sheet),
      outline: c(outline, other.outline),
      outlineStrong: c(outlineStrong, other.outlineStrong),
      text: c(text, other.text),
      textMuted: c(textMuted, other.textMuted),
      textFaint: c(textFaint, other.textFaint),
      accent: c(accent, other.accent),
      accentWarm: c(accentWarm, other.accentWarm),
      success: c(success, other.success),
      danger: c(danger, other.danger),
      track: c(track, other.track),
      scrim: c(scrim, other.scrim),
      shadow: c(shadow, other.shadow),
      textShadow: t < .5 ? textShadow : other.textShadow,
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// Colours of the current light/dark theme.
  AppPalette get pal => Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

abstract final class AppTheme {
  static ThemeData get dark => _build(
    AppPalette.dark,
    ColorScheme.fromSeed(
      seedColor: AppColors.apricot,
      brightness: Brightness.dark,
      primary: AppColors.apricot,
      onPrimary: AppColors.plumDeep,
      secondary: AppColors.gold,
      onSecondary: AppColors.plumDeep,
      error: AppColors.danger,
      surface: AppPalette.dark.surface,
      onSurface: AppColors.cream,
    ),
  );

  static ThemeData get light => _build(
    AppPalette.light,
    ColorScheme.fromSeed(
      seedColor: AppColors.apricot,
      brightness: Brightness.light,
      primary: const Color(0xFFB65A14),
      onPrimary: Colors.white,
      secondary: AppColors.goldDeep,
      onSecondary: AppColors.ink,
      error: AppPalette.light.danger,
      surface: AppPalette.light.surface,
      onSurface: AppColors.ink,
    ),
  );

  static ThemeData _build(AppPalette p, ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.scaffold,
      extensions: [p],
    );
    final text = base.textTheme.apply(bodyColor: p.text, displayColor: p.text);
    return base.copyWith(
      textTheme: text,
      iconTheme: IconThemeData(color: p.text),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: (p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
          statusBarColor: Colors.transparent,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.sheet,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(backgroundColor: p.sheet, surfaceTintColor: Colors.transparent),
      popupMenuTheme: PopupMenuThemeData(color: p.sheet, surfaceTintColor: Colors.transparent),
      cardTheme: CardThemeData(color: p.surface, surfaceTintColor: Colors.transparent, elevation: 0),
      dividerTheme: DividerThemeData(color: p.outline),
      listTileTheme: ListTileThemeData(textColor: p.text, iconColor: p.textMuted),
      tabBarTheme: TabBarThemeData(
        labelColor: p.accent,
        unselectedLabelColor: p.textMuted,
        indicatorColor: p.accent,
        dividerColor: p.outline,
        labelStyle: text.titleSmall!.copyWith(fontWeight: FontWeight.w900, fontSize: 15),
        unselectedLabelStyle: text.titleSmall!.copyWith(fontWeight: FontWeight.w800, fontSize: 15),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: p.surfaceMuted,
        selectedColor: AppColors.gold,
        side: BorderSide(color: p.outline),
        labelStyle: text.labelLarge!.copyWith(fontWeight: FontWeight.w800, color: p.text),
        secondaryLabelStyle: text.labelLarge!.copyWith(fontWeight: FontWeight.w900, color: AppColors.ink),
        checkmarkColor: AppColors.ink,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: p.glass,
          foregroundColor: p.text,
          selectedBackgroundColor: AppColors.gold,
          selectedForegroundColor: AppColors.ink,
          side: BorderSide(color: p.outlineStrong),
          textStyle: text.labelLarge!.copyWith(fontWeight: FontWeight.w900),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: p.textFaint),
        labelStyle: TextStyle(color: p.textMuted),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: p.accent),
    );
  }
}

/// Text shadow for captions on busy art in the dark look. Prefer `context.pal.textShadow`,
/// which also works in the light theme.
const kTextShadow = [Shadow(color: Color(0xAA000000), blurRadius: 8, offset: Offset(0, 2))];
