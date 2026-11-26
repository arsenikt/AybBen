import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../assets/app_assets.dart';
import '../assets/asset_registry.dart';
import '../audio/sfx.dart';
import '../theme/app_theme.dart';
import 'game_image.dart';

// ---------------------------------------------------------------------------
// Shake
// ---------------------------------------------------------------------------

class ShakeController extends ChangeNotifier {
  void shake() => notifyListeners();
}

/// Horizontal damped shake, triggered by [ShakeController.shake].
class Shake extends StatefulWidget {
  const Shake({super.key, required this.controller, required this.child});

  final ShakeController controller;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onShake);
  }

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onShake);
      widget.controller.addListener(_onShake);
    }
  }

  void _onShake() => _c.forward(from: 0);

  @override
  void dispose() {
    widget.controller.removeListener(_onShake);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        final dx = math.sin(t * math.pi * 8) * 14 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Confetti
// ---------------------------------------------------------------------------

/// One-shot confetti burst from the top of the screen. Rebuild with a new
/// [key] to fire again.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.count = 90});

  final int count;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..forward();
  late final List<_Particle> _particles;

  static const _colors = [
    AppColors.apricot,
    AppColors.pomegranate,
    AppColors.gold,
    AppColors.mint,
    AppColors.sky,
    Color(0xFFFF8FB1),
  ];

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _particles = List.generate(widget.count, (_) {
      return _Particle(
        x: r.nextDouble(),
        vx: (r.nextDouble() - .5) * .5,
        vy: .6 + r.nextDouble() * .9,
        delay: r.nextDouble() * .25,
        spin: (r.nextDouble() - .5) * 18,
        size: 6 + r.nextDouble() * 7,
        color: _colors[r.nextInt(_colors.length)],
        round: r.nextBool(),
      );
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _ConfettiPainter(_particles, _c.value), size: Size.infinite),
      ),
    );
  }
}

class _Particle {
  _Particle({
    required this.x,
    required this.vx,
    required this.vy,
    required this.delay,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });

  final double x, vx, vy, delay, spin, size;
  final Color color;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.t);

  final List<_Particle> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final lt = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (lt <= 0) continue;
      final x = (p.x + p.vx * lt + math.sin(lt * 9 + p.spin) * .02) * size.width;
      final y = (-0.05 + p.vy * lt * lt * 1.2) * size.height;
      final paint = Paint()..color = p.color.withValues(alpha: (1 - lt * .8).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * lt);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2.4, paint);
      } else {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * .5), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

// ---------------------------------------------------------------------------
// Buttons & badges
// ---------------------------------------------------------------------------

/// Chunky casual-game button with a 3D "lip", press-down animation and sfx.
class JuicyButton extends StatefulWidget {
  const JuicyButton({
    super.key,
    required this.label,
    required this.onTap,
    this.gradient = AppGradients.gold,
    this.shadow = AppColors.goldDeep,
    this.icon,
    this.height = 56,
    this.fontSize = 20,
    this.textColor = const Color(0xFF3A2352),
    this.expand = false,
    this.padding = 22,
  });

  final String label;
  final VoidCallback? onTap;
  final Gradient gradient;
  final Color shadow;
  final IconData? icon;
  final double height;
  final double fontSize;
  final Color textColor;
  final bool expand;

  /// Horizontal inner padding.
  final double padding;

  @override
  State<JuicyButton> createState() => _JuicyButtonState();
}

class _JuicyButtonState extends State<JuicyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    const lip = 5.0;
    // White labels on bright gradients get a soft drop shadow to stay crisp.
    final lightText = widget.textColor.computeLuminance() > .5;
    final label = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w900,
        color: widget.textColor,
        letterSpacing: .3,
        shadows: lightText ? const [Shadow(color: Color(0x66000000), blurRadius: 3, offset: Offset(0, 1))] : null,
      ),
    );
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, color: widget.textColor, size: widget.fontSize + 4),
          const SizedBox(width: 8),
        ],
        if (widget.expand) Flexible(child: label) else label,
      ],
    );
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp:
            enabled
                ? (_) {
                  setState(() => _down = false);
                  SfxService.instance.play(Sfx.tap);
                  widget.onTap!();
                }
                : null,
        child: DecoratedBox(
          decoration: BoxDecoration(color: widget.shadow, borderRadius: BorderRadius.circular(widget.height / 2)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 70),
            height: widget.height,
            margin: EdgeInsets.only(top: _down ? lip : 0, bottom: _down ? 0 : lip),
            padding: EdgeInsets.symmetric(horizontal: widget.padding),
            decoration: BoxDecoration(
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(widget.height / 2),
              border: Border.all(color: Colors.white.withValues(alpha: .55), width: 2),
            ),
            alignment: widget.expand ? Alignment.center : null,
            child: widget.expand ? content : Center(widthFactor: 1, child: content),
          ),
        ),
      ),
    );
  }
}

/// Coin icon + animated number.
class CoinBadge extends StatelessWidget {
  const CoinBadge({super.key, required this.coins, this.size = 22});

  final int coins;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 12, 3),
      decoration: BoxDecoration(
        color: p.glass,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: AppColors.goldDeep.withValues(alpha: .7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CoinIcon(size: size),
          const SizedBox(width: 6),
          TweenAnimationBuilder<int>(
            tween: IntTween(end: coins),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder:
                (context, v, _) =>
                    Text('$v', style: TextStyle(fontSize: size * .75, fontWeight: FontWeight.w900, color: p.accent)),
          ),
        ],
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return AssetAware(
      assetKey: AppAssets.uiCoin,
      fallback: _DrawnCoin(size: size),
      child: SizedBox.square(
        dimension: size,
        child: const GameImage(AppAssets.uiCoin, fit: BoxFit.contain, shimmer: false),
      ),
    );
  }
}

class _DrawnCoin extends StatelessWidget {
  const _DrawnCoin({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.gold,
        border: Border.all(color: AppColors.goldDeep, width: size * .08),
      ),
      child: Text(
        'Ա',
        style: TextStyle(fontSize: size * .52, fontWeight: FontWeight.w900, color: const Color(0xFF8A5A12), height: 1),
      ),
    );
  }
}

/// Shows [child] when [assetKey] exists in the bundle, otherwise [fallback].
/// Handy for small UI where a drawn widget beats a generic placeholder.
class AssetAware extends StatelessWidget {
  const AssetAware({super.key, required this.assetKey, required this.fallback, required this.child});

  final String assetKey;
  final Widget fallback;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AssetRegistry.instance.has(assetKey) ? child : fallback;
  }
}
