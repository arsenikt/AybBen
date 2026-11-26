import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/audio/sfx.dart';
import '../../core/audio/voice.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/speak_button.dart';
import '../../engine/mini_game_controller.dart';
import '../../engine/mini_game_level.dart';
import '../../engine/mini_game_registry.dart';
import '../../core/l10n/l10n.dart';

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

final _punct = RegExp(r'^[,։.!?:«»"]+|[,։.!?:«»"]+$');

/// Splits a sentence into word tiles, dropping commas and the final `։`.
/// The Armenian question mark `՞` sits inside a word and stays with it.
List<String> sentenceTiles(String sentence) =>
    sentence.split(RegExp(r'\s+')).map((w) => w.replaceAll(_punct, '')).where((w) => w.isNotEmpty).toList();

class BuildSentence {
  BuildSentence.fromJson(Map<String, dynamic> j)
    : hy = j['hy'] as String,
      ru = j['ru'] as String,
      tr = j['tr'] as String?,
      answers = [
        sentenceTiles(j['hy'] as String),
        for (final a in (j['alt'] as List?)?.cast<String>() ?? const <String>[]) sentenceTiles(a),
      ];

  final String hy;
  final String ru;
  final String? tr;

  /// The main word order first, then accepted alternatives.
  final List<List<String>> answers;
  List<String> get tiles => answers.first;

  bool accepts(List<String> words) => answers.any((a) => a.length == words.length && _same(a, words));

  static bool _same(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].toLowerCase() != b[i].toLowerCase()) return false;
    }
    return true;
  }
}

/// "Собери фразу": a Russian sentence, Armenian word tiles to put in order.
class SentenceBuilderLevel extends MiniGameLevel {
  SentenceBuilderLevel.fromJson(super.json)
    : sentences = (json['sentences'] as List).cast<Map<String, dynamic>>().map(BuildSentence.fromJson).toList(),
      distractors = (json['distractors'] as List?)?.cast<String>() ?? const [],
      extra = (json['extra'] as num?)?.toInt() ?? 2,
      minAccuracy = (json['minAccuracy'] as num?)?.toDouble() ?? .5,
      listen = json['listen'] as bool? ?? false,
      super.fromJson();

  @override
  String get type => 'sentence_builder';

  /// Dictation: the sentence is heard, not read in Russian (shown after the check).
  final bool listen;

  final List<BuildSentence> sentences;

  /// Extra wrong tiles to mix in.
  final List<String> distractors;
  final int extra;
  final double minAccuracy;
}

final sentenceBuilderDefinition = MiniGameDefinition<SentenceBuilderLevel>(
  type: 'sentence_builder',
  name: const L('Собери фразу', 'Build the phrase'),
  parse: SentenceBuilderLevel.fromJson,
  builder: (level, controller) => SentenceBuilderGame(level: level, controller: controller),
);

class _Tile {
  _Tile(this.id, this.text);

  final int id;
  final String text;
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class SentenceBuilderGame extends StatefulWidget {
  const SentenceBuilderGame({super.key, required this.level, required this.controller});

  final SentenceBuilderLevel level;
  final MiniGameController controller;

  @override
  State<SentenceBuilderGame> createState() => _SentenceBuilderGameState();
}

class _SentenceBuilderGameState extends State<SentenceBuilderGame> {
  int _index = 0;
  late List<_Tile> _bank;
  final List<_Tile> _placed = [];

  /// null = building, true/false = checked.
  bool? _verdict;

  MiniGameController get _c => widget.controller;
  BuildSentence get _sentence => widget.level.sentences[_index];

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final s = _sentence;
    final words = [...s.tiles];
    final lower = words.map((w) => w.toLowerCase()).toSet();
    final extra = (widget.level.distractors.where((d) => !lower.contains(d.toLowerCase())).toSet().toList()
          ..shuffle(_c.random))
        .take(widget.level.extra);
    final all = [...words, ...extra]..shuffle(_c.random);
    _bank = [for (var i = 0; i < all.length; i++) _Tile(i, all[i])];
    _placed.clear();
    _verdict = null;
  }

  void _place(_Tile t) {
    if (!_c.isPlaying || _verdict != null || _placed.contains(t)) return;
    SfxService.instance.play(Sfx.tap);
    VoiceService.instance.speak(t.text);
    setState(() => _placed.add(t));
    if (_placed.length == _sentence.tiles.length) _check();
  }

  void _unplace(_Tile t) {
    if (!_c.isPlaying || _verdict != null) return;
    setState(() => _placed.remove(t));
  }

  void _check() {
    final ok = _sentence.accepts(_placed.map((t) => t.text).toList());
    setState(() => _verdict = ok);
    VoiceService.instance.auto(_sentence.hy);
    if (ok) {
      _c.registerCorrect(base: 30);
    } else {
      _c.registerWrong(timePenalty: 2);
    }
    // Show the right sentence a bit longer after a mistake — that's the lesson.
    Future.delayed(Duration(milliseconds: ok ? 800 : 2200), _advance);
  }

  void _advance() {
    if (!mounted || _c.isOver) return;
    if (_index + 1 >= widget.level.sentences.length) {
      final total = _c.correct + _c.wrong;
      if (total == 0 || _c.correct / total >= widget.level.minAccuracy) {
        _c.win();
      } else {
        _c.lose(tr('Порядок слов пока хромает — ещё раз!', 'The word order is not quite there yet. Try again!'));
      }
      return;
    }
    setState(() {
      _index++;
      _deal();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _sentence;
    final verdictColor = switch (_verdict) {
      true => AppColors.mint,
      false => AppColors.danger,
      null => AppColors.gold,
    };
    // Scrolls instead of overflowing on short screens; the Spacer still pushes
    // the tile bank to the bottom when there is room.
    return LayoutBuilder(
      builder:
          (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 20)),
              child: IntrinsicHeight(child: _content(s, verdictColor)),
            ),
          ),
    );
  }

  /// Dictation needs the recording; without it the lesson falls back to translating.
  bool get _dictation => widget.level.listen && VoiceService.instance.has(_sentence.hy);

  Widget _translatePrompt(BuildSentence s) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: Text(tr('Переведи на армянский', 'Translate into Armenian'), style: TextStyle(color: AppColors.dusk, fontSize: 13))),
          if (_verdict != null) ...[const SizedBox(width: 8), SpeakButton(s.hy, size: 30)],
        ],
      ),
      const SizedBox(height: 4),
      Text(
        s.ru,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.plum),
      ),
    ],
  );

  Widget _listenPrompt(BuildSentence s) => SpeakOnShow(
    key: ValueKey('say$_index'),
    text: s.hy,
    listenable: _c,
    ready: () => _c.isPlaying,
    delay: const Duration(milliseconds: 300),
    child: Column(
      children: [
        Text(tr('Послушай и собери фразу', 'Listen and build the phrase'), style: TextStyle(color: AppColors.dusk, fontSize: 13)),
        const SizedBox(height: 8),
        SpeakButton(s.hy, size: 64),
        const SizedBox(height: 6),
        Text(
          _verdict == null ? tr('Нажми, чтобы послушать ещё раз', 'Tap to listen again') : s.ru,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: _verdict == null ? 13 : 20,
            fontWeight: _verdict == null ? FontWeight.w600 : FontWeight.w900,
            color: _verdict == null ? AppColors.dusk : AppColors.plum,
          ),
        ),
      ],
    ),
  );

  Widget _content(BuildSentence s, Color verdictColor) {
    final pal = context.pal;
    return Column(
      children: [
        Glass(
          strong: true,
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          child: Text(
            tr('Фраза ${_index + 1}/${widget.level.sentences.length}', 'Phrase ${_index + 1}/${widget.level.sentences.length}'),
            style: TextStyle(fontWeight: FontWeight.w900, color: pal.text),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          key: ValueKey('prompt$_index'),
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(20),
            border: pal.isDark ? null : Border.all(color: AppColors.goldDeep.withValues(alpha: .45)),
            boxShadow: [BoxShadow(color: pal.shadow, blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: _dictation ? _listenPrompt(s) : _translatePrompt(s),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: -.1, end: 0),
        const SizedBox(height: 14),
        // Answer line.
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: pal.glassStrong,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: verdictColor, width: _verdict == null ? 1.5 : 3),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final t in _placed)
                _WordTile(key: ValueKey('p${t.id}'), text: t.text, onTap: () => _unplace(t), placed: true),
            ],
          ),
        ),
        if (_verdict == false) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.mintDeep, borderRadius: BorderRadius.circular(16)),
            child: Text(
              '✓ ${s.hy}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white),
            ),
          ).animate().fadeIn().scaleXY(begin: .9, end: 1),
        ],
        const Spacer(),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (final t in _bank)
              AnimatedOpacity(
                key: ValueKey('b$_index-${t.id}'),
                duration: const Duration(milliseconds: 150),
                opacity: _placed.contains(t) ? .15 : 1,
                child: _WordTile(text: t.text, onTap: () => _place(t)),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _WordTile extends StatelessWidget {
  const _WordTile({super.key, required this.text, required this.onTap, this.placed = false});

  final String text;
  final VoidCallback onTap;
  final bool placed;

  @override
  Widget build(BuildContext context) {
    final tile = GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors:
                placed ? const [Color(0xFFFFE08A), Color(0xFFF7C948)] : const [Color(0xFFF6E3CF), Color(0xFFD6AE8E)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF8E5A3C), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x88000000), offset: Offset(0, 3), blurRadius: 5)],
        ),
        child: Text(text, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFF4A2A1C))),
      ),
    );
    return placed ? tile.animate().scaleXY(begin: .7, end: 1, duration: 160.ms, curve: Curves.easeOutBack) : tile;
  }
}
