import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/assets/app_assets.dart';
import '../../core/audio/sfx.dart';
import '../../core/audio/voice.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/game_image.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/speak_button.dart';
import '../../data/armenian_alphabet.dart';
import '../../engine/mini_game_controller.dart';
import '../../engine/mini_game_level.dart';
import '../../engine/mini_game_registry.dart';
import '../../core/l10n/l10n.dart';

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

enum AskMode { sound, name, translit, mixed, words }

/// A word for the `words` mode: Armenian + transliteration + translation.
class SwipeWord {
  SwipeWord.fromJson(Map<String, dynamic> j)
    : hy = j['hy'] as String,
      tr = j['tr'] as String? ?? '',
      ru = j['ru'] as String;

  final String hy;
  final String tr;
  final String ru;
}

class TinderAlphabetLevel extends MiniGameLevel {
  TinderAlphabetLevel.fromJson(super.json)
    : letters = (json['letters'] as List?)?.cast<String>() ?? const [],
      words = (json['words'] as List?)?.cast<Map<String, dynamic>>().map(SwipeWord.fromJson).toList() ?? const [],
      cards = (json['cards'] as num?)?.toInt() ?? 8,
      ask = AskMode.values.byName(json['ask'] as String? ?? 'sound'),
      minAccuracy = (json['minAccuracy'] as num?)?.toDouble() ?? .6,
      super.fromJson();

  @override
  String get type => 'tinder_alphabet';

  final List<String> letters;

  /// Vocabulary for [AskMode.words]: the card shows a word, the claim is a translation.
  final List<SwipeWord> words;
  final int cards;
  final AskMode ask;
  final double minAccuracy;
}

/// One swipe card: a big Armenian [front] (letter or word), a small line under
/// it and a claim to accept or reject.
class LetterCard {
  const LetterCard(this.front, this.frontSub, this.claim, this.claimLabel, this.isTrue);

  final String front;
  final String frontSub;
  final String claim;
  final String claimLabel;
  final bool isTrue;
}

/// Builds a deck: ~half the cards claim the right sound/name/translation,
/// the rest a plausible wrong one taken from the same pool.
List<LetterCard> buildDeck(TinderAlphabetLevel level, math.Random rnd) {
  if (level.ask == AskMode.words) return _buildWordDeck(level, rnd);
  final pool = level.letters.map(letterByUpper).whereType<ArmLetter>().toList();
  final decoys = pool.length >= 3 ? pool : armenianAlphabet;
  return List.generate(level.cards, (i) {
    final letter = pool[rnd.nextInt(pool.length)];
    final mode =
        level.ask == AskMode.mixed ? [AskMode.sound, AskMode.name, AskMode.translit][rnd.nextInt(3)] : level.ask;
    final isTrue = rnd.nextBool();
    var shown = letter;
    if (!isTrue) {
      while (shown == letter) {
        shown = decoys[rnd.nextInt(decoys.length)];
      }
    }
    return switch (mode) {
      AskMode.name => LetterCard(letter.upper, letter.lower, '«${shown.name}»', tr('Это буква', 'This letter is'), isTrue),
      AskMode.translit => LetterCard(letter.upper, letter.lower, shown.translit, tr('Латиницей', 'In Latin letters'), isTrue),
      _ => LetterCard(letter.upper, letter.lower, shown.sound, tr('Звучит как', 'Sounds like'), isTrue),
    };
  });
}

List<LetterCard> _buildWordDeck(TinderAlphabetLevel level, math.Random rnd) {
  final pool = level.words;
  return List.generate(level.cards, (i) {
    final word = pool[rnd.nextInt(pool.length)];
    final isTrue = pool.length < 2 || rnd.nextBool();
    var shown = word;
    while (!isTrue && shown.ru == word.ru) {
      shown = pool[rnd.nextInt(pool.length)];
    }
    return LetterCard(word.hy, word.tr, shown.ru, tr('Это значит', 'It means'), isTrue);
  });
}

final tinderAlphabetDefinition = MiniGameDefinition<TinderAlphabetLevel>(
  type: 'tinder_alphabet',
  name: const L('Tinder-Алфавит', 'Alphabet Swipe'),
  parse: TinderAlphabetLevel.fromJson,
  builder: (level, controller) => TinderAlphabetGame(level: level, controller: controller),
);

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class TinderAlphabetGame extends StatefulWidget {
  const TinderAlphabetGame({super.key, required this.level, required this.controller});

  final TinderAlphabetLevel level;
  final MiniGameController controller;

  @override
  State<TinderAlphabetGame> createState() => _TinderAlphabetGameState();
}

class _TinderAlphabetGameState extends State<TinderAlphabetGame> with SingleTickerProviderStateMixin {
  late final List<LetterCard> _deck = buildDeck(widget.level, widget.controller.random);
  int _index = 0;

  Offset _drag = Offset.zero;
  late final AnimationController _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  Offset _flyFrom = Offset.zero;
  Offset _flyTo = Offset.zero;
  bool? _pendingAnswer;

  MiniGameController get _c => widget.controller;

  /// Letters always show their lower case; words show transliteration only
  /// while the player still needs hints.
  bool get _showSub => widget.level.ask != AskMode.words || _c.difficulty.hints;

  bool get _wordMode => widget.level.ask == AskMode.words;

  @override
  void initState() {
    super.initState();
    _fly.addListener(
      () => setState(() => _drag = Offset.lerp(_flyFrom, _flyTo, Curves.easeOut.transform(_fly.value))!),
    );
    _fly.addStatusListener((s) {
      if (s == AnimationStatus.completed) _onFlyDone();
    });
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  void _answer(bool saysTrue) {
    if (!_c.isPlaying || _fly.isAnimating || _index >= _deck.length) return;
    SfxService.instance.play(Sfx.swipe);
    final w = MediaQuery.sizeOf(context).width;
    _pendingAnswer = saysTrue;
    _flyFrom = _drag;
    _flyTo = Offset(saysTrue ? w * 1.3 : -w * 1.3, _drag.dy + 40);
    _fly.forward(from: 0);
  }

  void _onFlyDone() {
    final card = _deck[_index];
    final right = _pendingAnswer == card.isTrue;
    // Letters are named after the swipe (hearing the name first would give it away).
    if (!_wordMode) VoiceService.instance.auto(card.front);
    if (right) {
      _c.registerCorrect();
    } else {
      _c.registerWrong(timePenalty: 1);
    }
    setState(() {
      _index++;
      _drag = Offset.zero;
      _pendingAnswer = null;
    });
    if (_index >= _deck.length) {
      final acc = _c.correct / _deck.length;
      if (acc >= widget.level.minAccuracy) {
        _c.win();
      } else {
        _c.lose(tr('Слишком много ошибок — попробуй ещё!', 'Too many mistakes, try again!'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        return Column(
          children: [
            _HostStrip(level: widget.level, index: _index, total: _deck.length),
            const SizedBox(height: 8),
            Expanded(child: _buildStack()),
            const SizedBox(height: 12),
            _buildButtons(),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Widget _buildStack() {
    return LayoutBuilder(
      builder: (context, box) {
        final cardW = math.min(box.maxWidth * .72, box.maxHeight * .62);
        final cardH = math.min(cardW * 1.35, box.maxHeight * .96);
        final children = <Widget>[];

        // Next card peeking behind.
        if (_index + 1 < _deck.length) {
          children.add(
            Transform.scale(
              scale: .92,
              child: Transform.translate(
                offset: const Offset(0, 18),
                child: Opacity(
                  opacity: .75,
                  child: _LetterCardView(card: _deck[_index + 1], width: cardW, height: cardH, showSub: _showSub),
                ),
              ),
            ),
          );
        }
        if (_index < _deck.length) {
          final card = _deck[_index];
          final w = box.maxWidth;
          final rot = (_drag.dx / w) * .45;
          final lean = (_drag.dx / (w * .35)).clamp(-1.0, 1.0);
          children.add(
            GestureDetector(
              onPanUpdate: (d) {
                if (!_c.isPlaying || _fly.isAnimating) return;
                setState(() => _drag += d.delta);
              },
              onPanEnd: (d) {
                if (!_c.isPlaying || _fly.isAnimating) return;
                final v = d.velocity.pixelsPerSecond.dx;
                if (_drag.dx.abs() > w * .22 || v.abs() > 900) {
                  _answer((_drag.dx + v * .1) > 0);
                } else {
                  setState(() => _drag = Offset.zero);
                }
              },
              child: Transform.translate(
                offset: _drag,
                child: Transform.rotate(
                  angle: rot,
                  child: SpeakOnShow(
                    key: ValueKey('say$_index'),
                    text: _wordMode ? card.front : null,
                    listenable: _c,
                    ready: () => _c.isPlaying,
                    delay: const Duration(milliseconds: 200),
                    child: _LetterCardView(
                      key: ValueKey(_index),
                      card: card,
                      width: cardW,
                      height: cardH,
                      lean: lean,
                      showSub: _showSub,
                      speak: _wordMode,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: children);
      },
    );
  }

  Widget _buildButtons() {
    final frozen = _c.isFrozen;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: JuicyButton(
              label: tr('Нет', 'No'),
              icon: Icons.close_rounded,
              gradient: AppGradients.red,
              shadow: const Color(0xFF7A1720),
              textColor: Colors.white,
              expand: true,
              onTap: _c.isPlaying ? () => _answer(false) : null,
            ),
          ),
          const SizedBox(width: 10),
          _FreezeButton(charges: _c.freezeCharges, active: frozen, onTap: _c.isPlaying ? () => _c.useFreeze() : null),
          const SizedBox(width: 10),
          Expanded(
            child: JuicyButton(
              label: tr('Да', 'Yes'),
              icon: Icons.check_rounded,
              gradient: AppGradients.mint,
              shadow: const Color(0xFF136A3C),
              textColor: Colors.white,
              expand: true,
              onTap: _c.isPlaying ? () => _answer(true) : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _HostStrip extends StatelessWidget {
  const _HostStrip({required this.level, required this.index, required this.total});

  final MiniGameLevel level;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold, width: 2)),
            child: ClipOval(child: GameImage(level.host, kind: PlaceholderKind.character, emoji: level.hostEmoji)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              heightFactor: 1,
              child:
                  (level.hostName ?? '').isEmpty
                      ? null
                      : Glass(
                        strong: true,
                        radius: 14,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        child: Text(
                          level.hostName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w800, color: pal.text),
                        ),
                      ),
            ),
          ),
          const SizedBox(width: 8),
          Glass(
            strong: true,
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Text(
              '${math.min(index + 1, total)}/$total',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: pal.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _LetterCardView extends StatelessWidget {
  const _LetterCardView({
    super.key,
    required this.card,
    required this.width,
    required this.height,
    this.lean = 0,
    this.showSub = true,
    this.speak = false,
  });

  final LetterCard card;
  final bool showSub;

  /// Show a speaker button for the Armenian side.
  final bool speak;
  final double width;
  final double height;

  /// -1 (swiping "no") .. 1 (swiping "yes") — tints the stamps.
  final double lean;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: AppGradients.card,
        border: Border.all(color: AppColors.gold, width: 3),
        boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          children: [
            // Optional ornamental frame art from Gemini.
            Positioned.fill(
              child: AssetAware(
                assetKey: AppAssets.uiCardFrame,
                fallback: const SizedBox.shrink(),
                child: GameImage(AppAssets.uiCardFrame, fit: BoxFit.cover, shimmer: false),
              ),
            ),
            Positioned.fill(
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        card.front,
                        style: TextStyle(
                          fontSize: card.front.length > 2 ? height * .16 : height * .3,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: AppColors.plum,
                          shadows: [Shadow(color: AppColors.gold.withValues(alpha: .8), blurRadius: 18)],
                        ),
                      ),
                    ),
                  ),
                  if (showSub)
                    Text(
                      card.frontSub,
                      style: TextStyle(
                        fontSize: card.front.length > 2 ? height * .06 : height * .1,
                        color: AppColors.dusk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const Spacer(),
                  Text(card.claimLabel, style: const TextStyle(color: AppColors.dusk, fontSize: 15)),
                  const SizedBox(height: 4),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(color: AppColors.plum, borderRadius: BorderRadius.circular(16)),
                    child: Text(
                      '${card.claim} ?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: card.claim.length > 12 ? 19 : 26,
                        fontWeight: FontWeight.w900,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                ],
              ),
            ),
            if (speak) Positioned(top: 12, right: 12, child: SpeakButton(card.front, size: 42)),
            if (lean > .05) _Stamp(text: tr('ДА', 'YES'), color: AppColors.mint, opacity: lean, alignment: Alignment.topLeft),
            if (lean < -.05)
              _Stamp(text: tr('НЕТ', 'NO'), color: AppColors.danger, opacity: -lean, alignment: Alignment.topRight),
          ],
        ),
      ),
    );
    return body
        .animate()
        .fadeIn(duration: 150.ms)
        .scaleXY(begin: .92, end: 1, duration: 220.ms, curve: Curves.easeOutBack);
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.text, required this.color, required this.opacity, required this.alignment});

  final String text;
  final Color color;
  final double opacity;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Opacity(
          opacity: opacity.clamp(0, 1),
          child: Transform.rotate(
            angle: alignment == Alignment.topLeft ? -.3 : .3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: color, width: 4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(text, style: TextStyle(color: color, fontSize: 30, fontWeight: FontWeight.w900)),
            ),
          ),
        ),
      ),
    );
  }
}

class _FreezeButton extends StatelessWidget {
  const _FreezeButton({required this.charges, required this.active, required this.onTap});

  final int charges;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = charges > 0 && !active && onTap != null;
    Widget btn = GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors:
                enabled || active
                    ? const [Color(0xFFBFF3FF), Color(0xFF3AA6D9)]
                    : [Colors.grey.shade600, Colors.grey.shade800],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: Border.all(color: Colors.white.withValues(alpha: .7), width: 2),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(
              dimension: 38,
              child: GameImage(AppAssets.uiFreeze, fit: BoxFit.contain, shimmer: false, emoji: '❄️'),
            ),
            if (charges > 0)
              Positioned(
                right: 0,
                top: 0,
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: AppColors.pomegranate,
                  child: Text(
                    '$charges',
                    style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (enabled) {
      btn = btn.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(end: 1.08, duration: 600.ms);
    }
    return btn;
  }
}
