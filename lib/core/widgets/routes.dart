import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Soft fade + zoom page transition used across the menus.
Route<void> fadeRoute(Widget page) => PageRouteBuilder(
  transitionDuration: const Duration(milliseconds: 350),
  pageBuilder: (_, __, ___) => page,
  transitionsBuilder:
      (_, a, __, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(a), child: child),
      ),
);

/// Small reusable ring with a value in the middle.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.size,
    required this.child,
    this.color = const Color(0xFF3CCB7F),
    this.stroke = 5,
  });

  final double value;
  final double size;
  final Widget child;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder:
                (context, v, _) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: stroke,
                  strokeCap: StrokeCap.round,
                  color: color,
                  backgroundColor: context.pal.track,
                ),
          ),
          Center(child: child),
        ],
      ),
    );
  }
}
