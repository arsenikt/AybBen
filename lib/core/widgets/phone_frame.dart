import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../assets/app_assets.dart';
import '../theme/app_theme.dart';
import 'game_image.dart';

/// Desktop and tablet: swiping the lesson feed and the lists with a mouse or a
/// trackpad works like a finger.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

/// The game is drawn for a portrait phone. In a wide window (a maximised
/// Windows app, a tablet) it stays a centred column over the home art.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  /// Width / height above which the window stops looking like a phone.
  static const _wideRatio = .75;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    if (size.height <= 0 || size.width / size.height <= _wideRatio) return child;
    final width = math.min(size.width, math.max(360.0, size.height * .56));
    return Stack(
      fit: StackFit.expand,
      children: [
        const GameImage(AppAssets.bgHome, kind: PlaceholderKind.background, palette: 'sunset'),
        ColoredBox(color: context.pal.scrim.withValues(alpha: .72)),
        Center(
          child: DecoratedBox(
            decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 40)]),
            child: SizedBox(
              width: width,
              height: size.height,
              child: ClipRect(
                child: MediaQuery(data: media.copyWith(size: Size(width, size.height)), child: child),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
