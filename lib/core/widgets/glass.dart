import 'package:flutter/material.dart';

import '../assets/app_assets.dart';
import '../theme/app_theme.dart';
import 'game_image.dart';

/// Translucent panel in the theme's colour for anything that sits on background art: HUD pills,
/// captions, headings. Keeps text readable over busy scenes in both themes.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.margin,
    this.radius = 20,
    this.strong = false,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;

  /// A denser panel for running text.
  final bool strong;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (strong ? p.glassStrong : p.glass),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? p.outline),
      ),
      child: child,
    );
  }
}

/// A topic's own scene (`bg_u_<id>`) as a card backdrop: the art on the right, fading into the
/// theme's card colour on the left where the text is.
class TopicScene extends StatelessWidget {
  const TopicScene({super.key, required this.scene, this.alignment = const Alignment(0, -.35), this.fade = .5});

  /// Background key from the course (`bg_u_food`).
  final String scene;
  final Alignment alignment;

  /// Where the text side ends, 0..1 from the left edge; the art shows through from there.
  final double fade;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final base = p.surface;
    return Stack(
      fit: StackFit.expand,
      children: [
        GameImage(
          AppAssets.background(scene),
          kind: PlaceholderKind.background,
          palette: p.isDark ? 'night' : 'morning',
          alignment: alignment,
          cacheWidth: 540,
          shimmer: false,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                base.withValues(alpha: .96),
                base.withValues(alpha: .86),
                base.withValues(alpha: p.isDark ? .32 : .22),
              ],
              stops: [0, fade, 1],
            ),
          ),
        ),
      ],
    );
  }
}
