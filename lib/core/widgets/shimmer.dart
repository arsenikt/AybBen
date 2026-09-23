import 'package:flutter/material.dart';

/// Lightweight shimmer (no extra package): a diagonal highlight sweeping over [child].
class Shimmer extends StatefulWidget {
  const Shimmer({
    super.key,
    required this.child,
    this.enabled = true,
    this.period = const Duration(milliseconds: 1800),
    this.highlight = const Color(0x55FFFFFF),
  });

  final Widget child;
  final bool enabled;
  final Duration period;
  final Color highlight;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.period);
    if (widget.enabled) _c.repeat();
  }

  @override
  void didUpdateWidget(Shimmer old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !_c.isAnimating) _c.repeat();
    if (!widget.enabled && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value * 3 - 1; // -1 .. 2 so the band fully enters and leaves
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback:
              (rect) => LinearGradient(
                begin: Alignment(-1 + t * 2 - 1, -1),
                end: Alignment(t * 2, 1),
                colors: [Colors.transparent, widget.highlight, Colors.transparent],
                stops: const [.35, .5, .65],
              ).createShader(rect),
          child: child,
        );
      },
    );
  }
}
