import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/assets/app_assets.dart';
import '../../core/audio/sfx.dart';
import '../../core/audio/voice.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/game_image.dart';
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

class BattleWord {
  BattleWord.fromJson(Map<String, dynamic> j)
    : hy = j['hy'] as String,
      tr = j['tr'] as String? ?? '',
      ru = j['ru'] as String? ?? '',
      tiles = splitArmenianWord(j['hy'] as String);

  final String hy;
  final String tr;
  final String ru;
  final List<String> tiles;
}

class WordBattleLevel extends MiniGameLevel {
  WordBattleLevel.fromJson(super.json)
    : words = (json['words'] as List).cast<Map<String, dynamic>>().map(BattleWord.fromJson).toList(),
      fortressHp = (json['fortressHp'] as num?)?.toInt() ?? 3,
      enemyTime = (json['enemyTime'] as num?)?.toDouble() ?? 7,
      hint = json['hint'] as bool? ?? true,
      gridSize = (json['gridSize'] as num?)?.toInt() ?? 12,
      enemy = json['enemy'] == null ? AppAssets.charLegionary : 'assets/characters/${json['enemy']}',
      enemyEmoji = json['enemyEmoji'] as String? ?? '🪖',
      super.fromJson();

  @override
  String get type => 'word_battle';

  final List<BattleWord> words;
  final int fortressHp;

  /// Seconds an enemy needs to walk from the right edge to the wall.
  final double enemyTime;

  /// Show the Armenian word ghosted in the slots.
  final bool hint;
  final int gridSize;
  final String enemy;
  final String enemyEmoji;
}

class _Tile {
  _Tile(this.id, this.letter);

  final int id;
  final String letter;
  bool used = false;
}

/// Target letters + random fillers, shuffled.
List<_Tile> _buildGrid(BattleWord word, int size, math.Random rnd) {
  final letters = [...word.tiles];
  while (letters.length < math.max(size, word.tiles.length)) {
    letters.add(armenianAlphabet[rnd.nextInt(armenianAlphabet.length)].upper);
  }
  letters.shuffle(rnd);
  return [for (var i = 0; i < letters.length; i++) _Tile(i, letters[i])];
}

final wordBattleDefinition = MiniGameDefinition<WordBattleLevel>(
  type: 'word_battle',
  name: const L('Слово-битва', 'Word Battle'),
  parse: WordBattleLevel.fromJson,
  builder: (level, controller) => WordBattleGame(level: level, controller: controller),
);

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class WordBattleGame extends StatefulWidget {
  const WordBattleGame({super.key, required this.level, required this.controller});

  final WordBattleLevel level;
  final MiniGameController controller;

  @override
  State<WordBattleGame> createState() => _WordBattleGameState();
}

class _WordBattleGameState extends State<WordBattleGame> with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  int _wordIndex = 0;
  int _filled = 0;
  late List<_Tile> _grid;
  late int _hp = widget.level.fortressHp;

  /// 0 = enemy at spawn (right), 1 = at the wall.
  double _enemyPos = 0;
  int _enemyKey = 0;
  bool _enemyDying = false;
  int _shotKey = 0;
  bool _wallHit = false;

  MiniGameController get _c => widget.controller;
  WordBattleLevel get _level => widget.level;
  BattleWord get _word => _level.words[_wordIndex];
  bool get _showHint => _level.hint || _c.difficulty.hints;

  @override
  void initState() {
    super.initState();
    _grid = _buildGrid(_word, _level.gridSize, _c.random);
    _c.addListener(_syncTicker);
    _syncTicker();
  }

  @override
  void dispose() {
    _c.removeListener(_syncTicker);
    _ticker.dispose();
    super.dispose();
  }

  void _syncTicker() {
    if (_c.isPlaying && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!_c.isPlaying && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt <= 0 || _c.isFrozen || _enemyDying) return;
    setState(() => _enemyPos += dt / _c.scaled(_level.enemyTime));
    if (_enemyPos >= 1) _enemyReachedWall();
  }

  void _enemyReachedWall() {
    SfxService.instance.play(Sfx.hit);
    _c.registerWrong();
    setState(() {
      _hp--;
      _enemyPos = 0;
      _enemyKey++;
      _wallHit = true;
    });
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _wallHit = false);
    });
    if (_hp <= 0) _c.lose(tr('Крепость пала!', 'The fortress has fallen!'));
  }

  void _tapTile(_Tile t) {
    if (!_c.isPlaying || t.used || _enemyDying) return;
    if (t.letter == _word.tiles[_filled]) {
      setState(() {
        t.used = true;
        _filled++;
      });
      _c.registerCorrect(base: 5);
      if (_filled == _word.tiles.length) _fire();
    } else {
      _c.registerWrong(timePenalty: .5);
    }
  }

  void _fire() {
    SfxService.instance.play(Sfx.hit);
    VoiceService.instance.auto(_word.hy);
    _c.addBonus(20 * _word.tiles.length, '${_word.hy.toUpperCase()}! 💥');
    setState(() {
      _shotKey++;
      _enemyDying = true;
    });
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      if (_wordIndex + 1 >= _level.words.length) {
        _c.win();
        return;
      }
      setState(() {
        _wordIndex++;
        _filled = 0;
        _grid = _buildGrid(_word, _level.gridSize, _c.random);
        _enemyPos = 0;
        _enemyKey++;
        _enemyDying = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(height: 190, child: _battlefield()),
        const SizedBox(height: 10),
        _wordPanel(),
        const SizedBox(height: 12),
        Expanded(child: _gridView()),
      ],
    );
  }

  Widget _battlefield() {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        const wallX = 96.0;
        const enemySize = 76.0;
        final startX = w - enemySize - 12;
        final x = startX + (wallX - startX) * _enemyPos.clamp(0, 1);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Ground strip.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 54,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Colors.black.withValues(alpha: .35)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            // Fortress.
            Positioned(
              left: 8,
              bottom: 8,
              width: 96,
              height: 130,
              child: AnimatedScale(
                scale: _wallHit ? .9 : 1,
                duration: const Duration(milliseconds: 120),
                child: Column(
                  children: [
                    _HpHearts(hp: _hp, max: _level.fortressHp),
                    const SizedBox(height: 4),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: GameImage(AppAssets.uiFortress, fit: BoxFit.contain, emoji: '🏰', shimmer: false),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Enemy token.
            Positioned(
              left: x,
              bottom: 14,
              width: enemySize,
              height: enemySize,
              child: _EnemyToken(
                key: ValueKey(_enemyKey),
                asset: _level.enemy,
                emoji: _level.enemyEmoji,
                dying: _enemyDying,
                frozen: _c.isFrozen,
              ),
            ),
            // Projectile.
            if (_enemyDying)
              Positioned(
                key: ValueKey('shot$_shotKey'),
                left: wallX,
                bottom: 40,
                child: const Text('➶', style: TextStyle(fontSize: 42, color: AppColors.gold, shadows: kTextShadow))
                    .animate()
                    .moveX(begin: 0, end: math.max(0, x - wallX - 20), duration: 260.ms, curve: Curves.easeIn)
                    .then()
                    .fadeOut(duration: 80.ms),
              ),
          ],
        );
      },
    );
  }

  Widget _wordPanel() {
    final word = _word;
    final pal = context.pal;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: pal.glassStrong,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.goldDeep.withValues(alpha: .6)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: word.ru,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: pal.accent),
                      ),
                      TextSpan(
                        text: '  · ${word.tr}',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: pal.textMuted),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              SpeakButton(word.hy, size: 36, tooltip: tr('Как звучит слово', 'How the word sounds')),
              const SizedBox(width: 8),
              Text(
                '${_wordIndex + 1}/${_level.words.length} ⚔',
                style: TextStyle(fontWeight: FontWeight.w800, color: pal.text),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < word.tiles.length; i++)
                _Slot(letter: word.tiles[i], filled: i < _filled, showHint: _showHint, isNext: i == _filled),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gridView() {
    return LayoutBuilder(
      builder: (context, box) {
        const cols = 4;
        final rows = (_grid.length / cols).ceil();
        final size = math.min(
          (box.maxWidth - 32 - (cols - 1) * 10) / cols,
          (box.maxHeight - 16 - (rows - 1) * 10) / rows,
        );
        return Center(
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final t in _grid)
                _LetterTile(key: ValueKey('${_wordIndex}_${t.id}'), tile: t, size: size, onTap: () => _tapTile(t)),
            ],
          ),
        );
      },
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.letter, required this.filled, required this.showHint, required this.isNext});

  final String letter;
  final bool filled;
  final bool showHint;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: letter.length > 1 ? 58 : 42,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? AppColors.gold : pal.surfaceMuted.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isNext ? AppColors.apricot : pal.outlineStrong, width: isNext ? 2.5 : 1.5),
      ),
      child: Text(
        filled || showHint ? letter : '',
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w900,
          // Ghost letters (hints for beginners) stay faint but legible.
          color: filled ? AppColors.ink : pal.textFaint.withValues(alpha: .55),
        ),
      ),
    );
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({super.key, required this.tile, required this.size, required this.onTap});

  final _Tile tile;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: tile.used ? .18 : 1,
      child: GestureDetector(
        onTapDown: (_) => onTap(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .2),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF6E3CF), Color(0xFFD6AE8E)],
            ),
            border: Border.all(color: const Color(0xFF8E5A3C), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 4), blurRadius: 6)],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(size * .2),
                  child: AssetAware(
                    assetKey: AppAssets.uiStoneTile,
                    fallback: const SizedBox.shrink(),
                    child: GameImage(AppAssets.uiStoneTile, shimmer: false),
                  ),
                ),
              ),
              Text(
                tile.letter,
                style: TextStyle(
                  fontSize: size * (tile.letter.length > 1 ? .36 : .5),
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF4A2A1C),
                ),
              ),
            ],
          ),
        ),
      ),
    ).animate().scaleXY(begin: .6, end: 1, duration: 260.ms, curve: Curves.easeOutBack);
  }
}

class _EnemyToken extends StatelessWidget {
  const _EnemyToken({super.key, required this.asset, required this.emoji, required this.dying, required this.frozen});

  final String asset;
  final String emoji;
  final bool dying;
  final bool frozen;

  @override
  Widget build(BuildContext context) {
    Widget token = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: frozen ? AppColors.ice : AppColors.pomegranate, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10, offset: Offset(0, 6))],
      ),
      child: ClipOval(child: GameImage(asset, kind: PlaceholderKind.character, emoji: emoji)),
    );
    if (dying) {
      token = Stack(
        alignment: Alignment.center,
        children: [
          token.animate().then(delay: 250.ms).scaleXY(end: .2, duration: 300.ms).fadeOut(duration: 300.ms),
          const Text(
            '💥',
            style: TextStyle(fontSize: 56),
          ).animate().then(delay: 240.ms).scaleXY(begin: .2, end: 1.3, duration: 250.ms).fadeOut(delay: 200.ms),
        ],
      );
    } else {
      token = token
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .moveY(begin: 0, end: -6, duration: 280.ms, curve: Curves.easeInOut);
    }
    return token;
  }
}

class _HpHearts extends StatelessWidget {
  const _HpHearts({required this.hp, required this.max});

  final int hp;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max; i++)
          Icon(
            i < hp ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 20,
            color: i < hp ? AppColors.pomegranate : context.pal.textFaint,
          ),
      ],
    );
  }
}
