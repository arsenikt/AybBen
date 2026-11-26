import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../course/course.dart';
import '../assets/app_assets.dart';
import '../assets/asset_registry.dart';
import '../theme/app_theme.dart';
import 'game_image.dart';

/// A 3D Gemini icon from `assets/icons/` (see tools/art/slice_sheet.py).
/// Falls back to [fallback] (an emoji) when the file isn't in the bundle.
class ArtIcon extends StatelessWidget {
  const ArtIcon(this.name, {super.key, this.size = 24, this.fallback});

  final String name;
  final double size;
  final String? fallback;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: GameImage(AppAssets.icon(name), fit: BoxFit.contain, emoji: fallback, shimmer: false),
    );
  }
}

/// Icon + text in one line: replaces "🔥 12"-style captions.
class IconLabel extends StatelessWidget {
  const IconLabel(
    this.icon,
    this.text, {
    super.key,
    this.size = 20,
    this.style,
    this.fallback,
    this.gap = 5,
    this.maxLines = 1,
  });

  final String icon;
  final String text;
  final double size;
  final TextStyle? style;
  final String? fallback;
  final double gap;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtIcon(icon, size: size, fallback: fallback),
        SizedBox(width: gap),
        Flexible(child: Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style)),
      ],
    );
  }
}

/// Icon key for a word's emoji: `w_<code points without FE0F/ZWJ in hex>` (tools/art/jobs.py, word_key).
String wordIconKey(String emoji) =>
    'w_${emoji.runes.where((r) => r != 0xFE0F && r != 0x200D).map((r) => r.toRadixString(16)).join('-')}';

/// A dictionary word's picture: its 3D icon, digits (keycap emoji, ֏, %) on a stone tile, the emoji as a fallback.
class WordIcon extends StatelessWidget {
  const WordIcon(this.emoji, {super.key, this.size = 36});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final runes = emoji.runes.toList();
    if (runes.contains(0x20E3) || emoji == '֏' || emoji == '％') {
      return LetterTile(letter: String.fromCharCode(runes.first), size: size * .9);
    }
    return ArtIcon(wordIconKey(emoji), size: size, fallback: emoji);
  }
}

/// A topic's picture: a 3D icon, or for alphabet topics its letter carved on a tuff tile.
class UnitBadge extends StatelessWidget {
  const UnitBadge({super.key, required this.unit, this.size = 40, this.locked = false});

  final CourseUnit unit;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    if (locked) return ArtIcon('ico_lock', size: size * .8, fallback: '🔒');
    if (unit.letters.isNotEmpty) return LetterTile(letter: unit.emoji, size: size * .92);
    return ArtIcon(unit.icon, size: size, fallback: unit.emoji);
  }
}

/// An Armenian letter on the stone tile used by the word battle.
class LetterTile extends StatelessWidget {
  const LetterTile({super.key, required this.letter, this.size = 40});

  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(size * .2),
              child: GameImage(AppAssets.uiStoneTile, shimmer: false, emoji: ''),
            ),
          ),
          Text(
            letter,
            style: TextStyle(fontSize: size * .56, fontWeight: FontWeight.w900, color: AppColors.plum, height: 1.1),
          ),
        ],
      ),
    );
  }
}

/// Round medallion (`node_*` in assets/icons/) with [child] in its empty center.
/// Without the art it draws a plain gradient disc with a white ring.
class Medallion extends StatelessWidget {
  const Medallion({
    super.key,
    required this.medal,
    required this.fallback,
    required this.child,
    this.size = 80,
    this.glow,
  });

  final String medal;
  final Gradient fallback;
  final Widget child;
  final double size;
  final Color? glow;

  @override
  Widget build(BuildContext context) {
    final art = AssetRegistry.instance.has(AppAssets.icon(medal));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: art ? null : fallback,
        border: art ? null : Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: glow?.withValues(alpha: .7) ?? Colors.black45,
            blurRadius: glow != null ? 24 : 8,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [if (art) Positioned.fill(child: ArtIcon(medal, size: size)), child],
      ),
    );
  }
}

/// The game's card. Dark theme: plum velvet with a gold border and khachkar-knot corners (`ui_panel`,
/// stretched 9-slice). Light theme: a warm white card with a gold hairline. Without the asset, or with
/// [ornate] off (small tiles, where the knots would crowd the text), a plain card in the same colours.
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.glow,
    this.tint,
    this.ornate = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  /// Outer glow, e.g. gold for the current topic.
  final Color? glow;

  /// Colour wash over the card (topic palette), kept subtle.
  final Color? tint;

  /// Use the ornamental `ui_panel` art (dark theme only).
  final bool ornate;

  // ui_panel.webp is 512 px and its gold corners take ~72 px. At scale 3.2 the image is 160 logical px,
  // and centerSlice is given in those logical px: 25 dp corners, the rest stretches.
  static const _scale = 3.2;
  static const _slice = Rect.fromLTRB(25, 25, 135, 135);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final path = ornate && p.isDark ? AssetRegistry.instance.resolve(AppAssets.uiPanel) : null;
    final shadows = [
      if (glow != null) BoxShadow(color: glow!.withValues(alpha: p.isDark ? .55 : .5), blurRadius: 18, spreadRadius: 1),
      BoxShadow(color: p.shadow, blurRadius: 14, offset: const Offset(0, 6)),
    ];
    if (path == null) {
      final base = p.surface;
      return Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: tint == null ? base : Color.alphaBlend(tint!.withValues(alpha: p.isDark ? .16 : .08), base),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: glow ?? AppColors.goldDeep.withValues(alpha: p.isDark ? .55 : .45),
            width: glow != null ? 2 : 1.5,
          ),
          boxShadow: shadows,
        ),
        child: child,
      );
    }
    return Container(
      margin: margin,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: shadows),
      child: DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(path),
            centerSlice: _slice,
            scale: _scale,
            fit: BoxFit.fill,
            colorFilter: tint == null ? null : ColorFilter.mode(tint!.withValues(alpha: .22), BlendMode.srcATop),
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Full-screen painted backdrop for menu screens under a wash in the theme's colour, so cards and text
/// stay readable: dark plum in the dark theme, warm cream in the light one. [soft] decodes the art at a
/// low resolution — a defocused, calm backdrop for text-heavy screens.
class ScreenBackdrop extends StatelessWidget {
  const ScreenBackdrop({
    super.key,
    this.asset = AppAssets.bgPath,
    this.dim = .55,
    this.soft = false,
    this.alignment = Alignment.center,
  });

  final String asset;
  final double dim;
  final bool soft;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    // Dark text needs a lighter ground than light text needs a dark one.
    final d = p.isDark ? dim : math.min(dim + .14, .92);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: p.scaffold),
        GameImage(
          asset,
          kind: PlaceholderKind.background,
          palette: p.isDark ? 'night' : 'morning',
          alignment: alignment,
          cacheWidth: soft ? 320 : null,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                p.scrim.withValues(alpha: d * .7),
                p.scrim.withValues(alpha: d),
                p.scrim.withValues(alpha: math.min(d + .2, .97)),
              ],
              stops: const [0, .4, 1],
            ),
          ),
        ),
      ],
    );
  }
}
