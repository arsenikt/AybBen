import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio/sfx.dart';
import '../../core/theme/app_theme.dart';
import '../../engine/mini_game_controller.dart';
import '../../engine/mini_game_level.dart';
import '../../engine/mini_game_registry.dart';

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class MatchPair {
  MatchPair.fromJson(Map<String, dynamic> j) : a = j['a'] as String, b = j['b'] as String;

  /// Left column (Armenian).
  final String a;

  /// Right column (translation / sound).
  final String b;
}

/// "Пары": two shuffled columns, tap an Armenian word and its match.
class PairMatchLevel extends MiniGameLevel {
  PairMatchLevel.fromJson(super.json)
    : pairs = (json['pairs'] as List).cast<Map<String, dynamic>>().map(MatchPair.fromJson).toList(),
      perRound = (json['perRound'] as num?)?.toInt() ?? 5,
      super.fromJson();

  @override
  String get type => 'pair_match';

  final List<MatchPair> pairs;
  final int perRound;
}

final pairMatchDefinition = MiniGameDefinition<PairMatchLevel>(
  type: 'pair_match',
  displayName: 'Пары',
  parse: PairMatchLevel.fromJson,
  builder: (level, controller) => PairMatchGame(level: level, controller: controller),
);

/// Splits pairs into rounds of [PairMatchLevel.perRound].
List<List<MatchPair>> buildRounds(PairMatchLevel level, math.Random rnd) {
  final all = [...level.pairs]..shuffle(rnd);
  return [
    for (var i = 0; i < all.length; i += level.perRound) all.sublist(i, math.min(i + level.perRound, all.length)),
  ];
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class PairMatchGame extends StatefulWidget {
  const PairMatchGame({super.key, required this.level, required this.controller});

  final PairMatchLevel level;
  final MiniGameController controller;

  @override
  State<PairMatchGame> createState() => _PairMatchGameState();
}

enum _Side { left, right }

class _PairMatchGameState extends State<PairMatchGame> {
  late final List<List<MatchPair>> _rounds = buildRounds(widget.level, _c.random);
  int _round = 0;
  late List<MatchPair> _left;
  late List<MatchPair> _right;
  final Set<MatchPair> _done = {};
  MatchPair? _selected;
  _Side? _selectedSide;

  /// The two tiles briefly flashed red after a wrong match.
  List<(MatchPair, _Side)>? _wrong;

  MiniGameController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _dealRound();
  }

  void _dealRound() {
    final pairs = _rounds[_round];
    _left = [...pairs]..shuffle(_c.random);
    _right = [...pairs]..shuffle(_c.random);
    _done.clear();
    _selected = null;
    _selectedSide = null;
  }

  void _tap(MatchPair p, _Side side) {
    if (!_c.isPlaying || _done.contains(p) || _wrong != null) return;
    SfxService.instance.play(Sfx.tap);
    if (_selected == null || _selectedSide == side) {
      setState(() {
        _selected = p;
        _selectedSide = side;
      });
      return;
    }
    final first = _selected!;
    if (identical(first, p)) {
      _c.registerCorrect();
      setState(() {
        _done.add(p);
        _selected = null;
        _selectedSide = null;
      });
      if (_done.length == _left.length) _roundCleared();
    } else {
      _c.registerWrong(timePenalty: .5);
      setState(() {
        _wrong = [(first, _selectedSide!), (p, side)];
        _selected = null;
        _selectedSide = null;
      });
      Future.delayed(const Duration(milliseconds: 420), () {
        if (mounted) setState(() => _wrong = null);
      });
    }
  }

  void _roundCleared() {
    Future.delayed(const Duration(milliseconds: 380), () {
      if (!mounted || !_c.isPlaying) return;
      if (_round + 1 >= _rounds.length) {
        _c.win();
        return;
      }
      setState(() {
        _round++;
        _dealRound();
      });
    });
  }

  _TileState _stateOf(MatchPair p, _Side side) {
    if (_done.contains(p)) return _TileState.done;
    if (_wrong?.any((w) => identical(w.$1, p) && w.$2 == side) ?? false) return _TileState.wrong;
    if (identical(_selected, p) && _selectedSide == side) return _TileState.selected;
    return _TileState.idle;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Раунд ${_round + 1}/${_rounds.length}',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, shadows: kTextShadow),
        ),
        const SizedBox(height: 4),
        const Text('Соедини пары', style: TextStyle(color: AppColors.tuffLight, shadows: kTextShadow)),
        const SizedBox(height: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
            child: KeyedSubtree(
              key: ValueKey(_round),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _column(_left, _Side.left)),
                  const SizedBox(width: 12),
                  Expanded(child: _column(_right, _Side.right)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _column(List<MatchPair> items, _Side side) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: _PairTile(
                text: side == _Side.left ? items[i].a : items[i].b,
                armenian: side == _Side.left,
                state: _stateOf(items[i], side),
                onTap: () => _tap(items[i], side),
              ).animate().fadeIn(delay: (60 * i).ms).slideX(begin: side == _Side.left ? -.2 : .2, end: 0),
            ),
          ),
      ],
    );
  }
}

enum _TileState { idle, selected, wrong, done }

class _PairTile extends StatelessWidget {
  const _PairTile({required this.text, required this.armenian, required this.state, required this.onTap});

  final String text;
  final bool armenian;
  final _TileState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (state) {
      _TileState.selected => (AppColors.gold, AppColors.plum, Colors.white),
      _TileState.wrong => (AppColors.danger, Colors.white, Colors.white),
      _TileState.done => (AppColors.mint.withValues(alpha: .35), Colors.white54, Colors.transparent),
      _TileState.idle => (AppColors.cream, AppColors.plum, Colors.white70),
    };
    return GestureDetector(
      onTapDown: (_) => onTap(),
      child: AnimatedScale(
        scale: state == _TileState.selected ? 1.04 : (state == _TileState.done ? .94 : 1),
        duration: const Duration(milliseconds: 140),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 2),
            boxShadow:
                state == _TileState.done
                    ? null
                    : const [BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 4))],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: armenian ? 22 : 18,
                fontWeight: armenian ? FontWeight.w900 : FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
