import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import '../assets/app_assets.dart';
import '../assets/asset_registry.dart';

enum Sfx { tap, swipe, correct, wrong, combo, coin, win, lose, freeze, hit }

/// Fire-and-forget sound + haptics. Missing audio files are silently skipped,
/// so the game works before any sound is added to assets/audio/.
class SfxService {
  SfxService._();

  static final SfxService instance = SfxService._();

  static const _keys = {
    Sfx.tap: AppAssets.sfxTap,
    Sfx.swipe: AppAssets.sfxSwipe,
    Sfx.correct: AppAssets.sfxCorrect,
    Sfx.wrong: AppAssets.sfxWrong,
    Sfx.combo: AppAssets.sfxCombo,
    Sfx.coin: AppAssets.sfxCoin,
    Sfx.win: AppAssets.sfxWin,
    Sfx.lose: AppAssets.sfxLose,
    Sfx.freeze: AppAssets.sfxFreeze,
    Sfx.hit: AppAssets.sfxHit,
  };

  bool soundOn = true;
  bool hapticsOn = true;

  final List<AudioPlayer> _pool = [];
  int _next = 0;

  void play(Sfx sfx) {
    _haptic(sfx);
    if (!soundOn) return;
    final path = AssetRegistry.instance.resolve(_keys[sfx]);
    if (path == null) return;
    if (_pool.isEmpty) {
      for (var i = 0; i < 4; i++) {
        _pool.add(AudioPlayer()..setPlayerMode(PlayerMode.lowLatency));
      }
    }
    final player = _pool[_next++ % _pool.length];
    // AssetSource paths are relative to "assets/".
    player.play(AssetSource(path.replaceFirst('assets/', ''))).catchError((_) {});
  }

  void _haptic(Sfx sfx) {
    if (!hapticsOn) return;
    switch (sfx) {
      case Sfx.wrong || Sfx.hit || Sfx.lose:
        HapticFeedback.heavyImpact();
      case Sfx.combo || Sfx.win:
        HapticFeedback.mediumImpact();
      case Sfx.correct || Sfx.coin || Sfx.swipe:
        HapticFeedback.lightImpact();
      case Sfx.tap || Sfx.freeze:
        HapticFeedback.selectionClick();
    }
  }
}
