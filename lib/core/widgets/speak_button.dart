import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../audio/voice.dart';
import '../theme/app_theme.dart';
import '../l10n/l10n.dart';

/// Round speaker button that reads [text] aloud. Pulses while it speaks and
/// disappears when the text has no recording.
class SpeakButton extends StatelessWidget {
  const SpeakButton(
    this.text, {
    super.key,
    this.size = 44,
    this.color = AppColors.gold,
    this.iconColor = AppColors.plum,
    this.tooltip,
  });

  final String text;
  final double size;
  final Color color;
  final Color iconColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final voice = VoiceService.instance;
    if (!voice.has(text)) return const SizedBox.shrink();
    final key = VoiceService.keyOf(text);
    return ValueListenableBuilder<String?>(
      valueListenable: voice.speaking,
      builder: (context, speaking, _) {
        final on = speaking == key;
        Widget btn = Semantics(
          button: true,
          label: tooltip ?? tr('Послушать', 'Listen'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => voice.speak(text),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(color: Colors.white.withValues(alpha: .8), width: size > 40 ? 2.5 : 1.5),
                boxShadow: [
                  BoxShadow(
                    color: (on ? color : Colors.black).withValues(alpha: on ? .8 : .35),
                    blurRadius: on ? 14 : 6,
                    offset: on ? Offset.zero : const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(on ? Icons.graphic_eq_rounded : Icons.volume_up_rounded, color: iconColor, size: size * .56),
            ),
          ),
        );
        if (on) btn = btn.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.12, duration: 320.ms);
        return btn;
      },
    );
  }
}

/// Reads [text] once when it first appears — or, with a [ready] check, as
/// soon as that check turns true (e.g. when a mini-game leaves its intro).
/// Respects the "auto-play" setting.
class SpeakOnShow extends StatefulWidget {
  const SpeakOnShow({super.key, required this.text, required this.child, this.listenable, this.ready, this.delay});

  final String? text;
  final Widget child;
  final Listenable? listenable;
  final bool Function()? ready;
  final Duration? delay;

  @override
  State<SpeakOnShow> createState() => _SpeakOnShowState();
}

class _SpeakOnShowState extends State<SpeakOnShow> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    widget.listenable?.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    widget.listenable?.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_done || !mounted || !(widget.ready?.call() ?? true)) return;
    _done = true;
    widget.listenable?.removeListener(_check);
    final d = widget.delay;
    if (d == null) {
      VoiceService.instance.auto(widget.text);
    } else {
      Future.delayed(d, () {
        if (mounted) VoiceService.instance.auto(widget.text);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
