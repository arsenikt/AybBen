import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../assets/asset_registry.dart';
import '../theme/app_theme.dart';
import 'shimmer.dart';

enum PlaceholderKind { background, character, icon, meme }

/// Draws the real asset if it exists in the bundle, otherwise a styled
/// gradient placeholder with a shimmer. This is what lets the game run
/// before any Gemini art is generated.
class GameImage extends StatelessWidget {
  const GameImage(
    this.assetKey, {
    super.key,
    this.kind = PlaceholderKind.icon,
    this.fit = BoxFit.cover,
    this.label,
    this.emoji,
    this.icon,
    this.palette,
    this.shimmer = true,
    this.alignment = Alignment.center,
    this.cacheWidth,
  });

  final String? assetKey;
  final PlaceholderKind kind;
  final BoxFit fit;

  /// Caption on the placeholder (e.g. character name).
  final String? label;

  /// Big glyph on the placeholder (emoji or Armenian letter).
  final String? emoji;
  final IconData? icon;

  /// Gradient name for background placeholders: sunset / dusk / morning / night.
  final String? palette;
  final bool shimmer;
  final AlignmentGeometry alignment;

  /// Decode width in physical pixels. A small one gives a soft, defocused backdrop for free
  /// (and saves memory for thumbnails).
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    final path = AssetRegistry.instance.resolve(assetKey);
    final placeholder = _placeholder();
    if (path == null) return placeholder;
    return Image.asset(
      path,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      filterQuality: cacheWidth != null ? FilterQuality.medium : FilterQuality.low,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, sync) {
        if (sync || frame != null) return child;
        return placeholder;
      },
      errorBuilder: (_, __, ___) => placeholder,
    );
  }

  Widget _placeholder() {
    final Widget body = switch (kind) {
      PlaceholderKind.background => SceneBackdrop(palette: palette),
      PlaceholderKind.character => _CharacterPlaceholder(label: label, emoji: emoji),
      PlaceholderKind.meme => _MemePlaceholder(label: label, emoji: emoji),
      PlaceholderKind.icon => _IconPlaceholder(emoji: emoji, icon: icon),
    };
    return Shimmer(enabled: shimmer, child: body);
  }
}

/// Painted stand-in for a 9:16 background: sky gradient, sun glow,
/// twin peaks of Ararat with snow caps and layered tuff hills.
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({super.key, this.palette});

  final String? palette;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppGradients.byName(palette)),
      child: CustomPaint(
        painter: _AraratPainter(night: palette == 'night' || palette == 'dusk'),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _AraratPainter extends CustomPainter {
  _AraratPainter({required this.night});

  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    // Stars for evening palettes.
    if (night) {
      final rnd = math.Random(7);
      final star = Paint()..color = Colors.white.withValues(alpha: .7);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * .35), rnd.nextDouble() * 1.4 + .3, star);
      }
    }

    // Sun glow.
    final sunCenter = Offset(w * .72, h * .42);
    canvas.drawCircle(
      sunCenter,
      w * .45,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0xFFFFE3A8).withValues(alpha: .75), const Color(0xFFFFE3A8).withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: w * .45)),
    );

    // Big and Little Ararat.
    final baseY = h * .62;
    final mountain =
        Path()
          ..moveTo(-w * .1, baseY)
          ..lineTo(w * .38, h * .36)
          ..quadraticBezierTo(w * .43, h * .34, w * .48, h * .37)
          ..lineTo(w * .66, h * .48)
          ..lineTo(w * .78, h * .44)
          ..lineTo(w * 1.1, baseY)
          ..close();
    canvas.drawPath(
      mountain,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xFF9A7FA8).withValues(alpha: .85), const Color(0xFF6D5A86).withValues(alpha: .9)],
        ).createShader(Rect.fromLTWH(0, h * .34, w, baseY - h * .34)),
    );
    final snow =
        Path()
          ..moveTo(w * .31, h * .392)
          ..lineTo(w * .38, h * .36)
          ..quadraticBezierTo(w * .43, h * .34, w * .48, h * .37)
          ..lineTo(w * .54, h * .404)
          ..lineTo(w * .5, h * .397)
          ..lineTo(w * .46, h * .41)
          ..lineTo(w * .42, h * .396)
          ..lineTo(w * .37, h * .408)
          ..close();
    canvas.drawPath(snow, Paint()..color = Colors.white.withValues(alpha: .9));

    // Tuff hills in front.
    void hill(double y, double amp, Color c, double phase) {
      final p = Path()..moveTo(0, h);
      p.lineTo(0, y);
      for (var x = 0.0; x <= w; x += w / 24) {
        p.lineTo(x, y + math.sin(x / w * math.pi * 2 + phase) * amp);
      }
      p
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
    }

    hill(h * .66, h * .015, const Color(0xFFB77962).withValues(alpha: .85), 0);
    hill(h * .74, h * .02, const Color(0xFF8E5446).withValues(alpha: .9), 1.7);
    hill(h * .84, h * .018, const Color(0xFF5E3243), 3.1);
  }

  @override
  bool shouldRepaint(_AraratPainter old) => old.night != night;
}

class _CharacterPlaceholder extends StatelessWidget {
  const _CharacterPlaceholder({this.label, this.emoji});

  final String? label;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.3),
          radius: 1,
          colors: [Color(0xFFFFD8A0), Color(0xFFD9774F), Color(0xFF6B2F4F)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final s = math.min(c.maxWidth, c.maxHeight);
          return Stack(
            alignment: Alignment.center,
            children: [
              Text(emoji ?? '🙂', style: TextStyle(fontSize: s * .5)),
              if (label != null && s > 70)
                Positioned(
                  bottom: s * .06,
                  left: 4,
                  right: 4,
                  child: Text(
                    label!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: s * .1,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      shadows: kTextShadow,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MemePlaceholder extends StatelessWidget {
  const _MemePlaceholder({this.label, this.emoji});

  final String? label;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFC98B), Color(0xFFE77F67), Color(0xFF8A3B6B)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final s = math.min(c.maxWidth, c.maxHeight);
          return Center(child: Text(emoji ?? '😄', style: TextStyle(fontSize: s * .42)));
        },
      ),
    );
  }
}

class _IconPlaceholder extends StatelessWidget {
  const _IconPlaceholder({this.emoji, this.icon});

  final String? emoji;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final s = math.min(c.maxWidth, c.maxHeight);
        final size = s.isFinite ? s * .7 : 24.0;
        return Center(
          child:
              emoji != null
                  ? Text(emoji!, style: TextStyle(fontSize: size * .9))
                  : Icon(icon ?? Icons.image_outlined, size: size, color: AppColors.cream),
        );
      },
    );
  }
}
