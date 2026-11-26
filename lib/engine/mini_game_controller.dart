import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../core/audio/sfx.dart';
import 'difficulty.dart';
import 'mini_game_level.dart';
import '../core/l10n/l10n.dart';

enum GameStatus { ready, playing, paused, won, lost }

/// One-shot things that happened in a game. The host turns them into juice:
/// shake, floating points, combo banners, confetti, sounds.
sealed class GameEvent {
  const GameEvent();
}

class CorrectEvent extends GameEvent {
  const CorrectEvent(this.points, this.combo);
  final int points;
  final int combo;
}

class WrongEvent extends GameEvent {
  const WrongEvent();
}

class ComboEvent extends GameEvent {
  const ComboEvent(this.combo, this.label);
  final int combo;
  final String label;
}

class FreezeEvent extends GameEvent {
  const FreezeEvent(this.seconds);
  final double seconds;
}

/// Free-form floating text, e.g. "Վա՜յ! +50".
class ToastEvent extends GameEvent {
  const ToastEvent(this.text);
  final String text;
}

class FinishedEvent extends GameEvent {
  const FinishedEvent(this.result);
  final GameResult result;
}

class GameResult {
  const GameResult({
    required this.won,
    required this.score,
    required this.correct,
    required this.wrong,
    required this.bestCombo,
    required this.timeLeft,
    this.reason,
  });

  final bool won;
  final int score;
  final int correct;
  final int wrong;
  final int bestCombo;
  final double timeLeft;
  final String? reason;

  double get accuracy => correct + wrong == 0 ? 0 : correct / (correct + wrong);

  /// 1..3 stars: winning gives one, accuracy and leftover time add the rest.
  int get stars {
    if (!won) return 0;
    var s = 1;
    if (accuracy >= .85) s++;
    if (wrong == 0 && timeLeft > 1) s++;
    return s;
  }
}

/// Shared runtime for every mini-game ("GameController").
///
/// Owns the countdown (with time-freeze), score, combo multiplier and the
/// win/lose lifecycle. Concrete games only call [registerCorrect],
/// [registerWrong], [win] / [lose] and read [isPlaying]; everything visual
/// around them is done by `MiniGameHost` listening to [events].
class MiniGameController extends ChangeNotifier {
  MiniGameController({
    required this.level,
    required this.seed,
    required TickerProvider vsync,
    this.difficulty = Difficulty.standard,
  }) : random = math.Random(seed),
       timeLimit = level.timeLimit * difficulty.timeScale,
       timeLeft = ValueNotifier(level.timeLimit * difficulty.timeScale) {
    _ticker = vsync.createTicker(_onTick);
  }

  final MiniGameLevel level;
  final Difficulty difficulty;

  /// Countdown length after the difficulty scaling.
  final double timeLimit;

  /// No countdown: the level is a learning one or the player is a beginner.
  bool get untimed => level.untimed || difficulty.untimed;

  /// Scales a per-game time budget (enemy walk, pop window) by difficulty.
  double scaled(double seconds) => seconds * difficulty.timeScale;

  /// Feed index — lets generated content differ every time a level repeats.
  final int seed;
  final math.Random random;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  final ValueNotifier<double> timeLeft;
  final ValueNotifier<double> freezeLeft = ValueNotifier(0);
  final _events = StreamController<GameEvent>.broadcast();

  Stream<GameEvent> get events => _events.stream;

  GameStatus _status = GameStatus.ready;
  GameStatus get status => _status;
  bool get isPlaying => _status == GameStatus.playing;
  bool get isOver => _status == GameStatus.won || _status == GameStatus.lost;

  int score = 0;
  int combo = 0;
  int bestCombo = 0;
  int correct = 0;
  int wrong = 0;

  /// Time-freeze power-ups earned through combos.
  int freezeCharges = 0;

  /// Earn a freeze charge every N combo.
  int freezeEvery = 5;

  /// What happens when the clock hits zero. Defaults to losing; games where
  /// "survive until the end" is the goal can override this.
  VoidCallback? onTimeUp;

  GameResult? result;

  double get timeFraction => (timeLeft.value / timeLimit).clamp(0, 1);
  int get multiplier => math.min(1 + combo ~/ 3, 5);
  bool get isFrozen => freezeLeft.value > 0;

  void start() {
    if (_status != GameStatus.ready) return;
    _setStatus(GameStatus.playing);
    _startTicker();
  }

  void pause() {
    if (_status != GameStatus.playing) return;
    _ticker.stop();
    _setStatus(GameStatus.paused);
  }

  void resume() {
    if (_status != GameStatus.paused) return;
    _setStatus(GameStatus.playing);
    _startTicker();
  }

  void _startTicker() {
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (!isPlaying || dt <= 0) return;
    if (freezeLeft.value > 0) {
      freezeLeft.value = math.max(0, freezeLeft.value - dt);
      return;
    }
    if (untimed) return;
    timeLeft.value = math.max(0, timeLeft.value - dt);
    if (timeLeft.value <= 0) {
      final handler = onTimeUp;
      if (handler != null) {
        handler();
        if (isPlaying) lose(tr('Время вышло!', 'Time is up!'));
      } else {
        lose(tr('Время вышло!', 'Time is up!'));
      }
    }
  }

  /// Adds points with the combo multiplier. Returns the points awarded.
  int registerCorrect({int base = 10}) {
    if (!isPlaying) return 0;
    correct++;
    combo++;
    bestCombo = math.max(bestCombo, combo);
    final points = base * multiplier;
    score += points;
    _emit(CorrectEvent(points, combo));
    SfxService.instance.play(Sfx.correct);

    final label = _comboLabel(combo);
    if (label != null) {
      _emit(ComboEvent(combo, label));
      SfxService.instance.play(Sfx.combo);
    }
    if (combo % freezeEvery == 0) freezeCharges++;
    notifyListeners();
    return points;
  }

  void registerWrong({double timePenalty = 0}) {
    if (!isPlaying) return;
    wrong++;
    combo = 0;
    final penalty = untimed ? 0 : timePenalty * difficulty.penaltyScale;
    if (penalty > 0) timeLeft.value = math.max(0, timeLeft.value - penalty);
    _emit(const WrongEvent());
    SfxService.instance.play(Sfx.wrong);
    notifyListeners();
  }

  void addBonus(int points, String text) {
    if (!isPlaying) return;
    score += points;
    _emit(ToastEvent(text));
    notifyListeners();
  }

  bool useFreeze({double seconds = 3}) {
    if (!isPlaying || freezeCharges <= 0 || isFrozen) return false;
    freezeCharges--;
    freezeLeft.value = seconds;
    _emit(FreezeEvent(seconds));
    SfxService.instance.play(Sfx.freeze);
    notifyListeners();
    return true;
  }

  void win() => _finish(true, null);

  void lose(String reason) => _finish(false, reason);

  void _finish(bool won, String? reason) {
    if (isOver) return;
    _ticker.stop();
    result = GameResult(
      won: won,
      score: score,
      correct: correct,
      wrong: wrong,
      bestCombo: bestCombo,
      timeLeft: timeLeft.value,
      reason: reason,
    );
    _setStatus(won ? GameStatus.won : GameStatus.lost);
    SfxService.instance.play(won ? Sfx.win : Sfx.lose);
    _emit(FinishedEvent(result!));
  }

  static String? _comboLabel(int c) => switch (c) {
    3 => 'Combo x3!',
    5 => 'Super Combo x5!',
    8 => 'Perfect Combo x8!',
    _ when c > 8 && c % 4 == 0 => 'Perfect Combo x$c!',
    _ => null,
  };

  void _setStatus(GameStatus s) {
    _status = s;
    notifyListeners();
  }

  void _emit(GameEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _events.close();
    timeLeft.dispose();
    freezeLeft.dispose();
    super.dispose();
  }
}
