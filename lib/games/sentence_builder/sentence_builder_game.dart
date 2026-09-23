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
      super.fromJson();

  @override
  String get type => 'sentence_builder';

  final List<BuildSentence> sentences;

  /// Extra wrong tiles to mix in.
  final List<String> distractors;
  final int extra;
  final double minAccuracy;
}

final sentenceBuilderDefinition = MiniGameDefinition<SentenceBuilderLevel>(
  type: 'sentence_builder',
  displayName: 'Собери фразу',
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
        _c.lose('Порядок слов пока хромает — ещё раз!');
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

  Widget _content(BuildSentence s, Color verdictColor) {
    return Column(
      children: [
        Text(
          'Фраза ${_index + 1}/${widget.level.sentences.length}',
          style: const TextStyle(fontWeight: FontWeight.w900, shadows: kTextShadow),
        ),
        const SizedBox(height: 10),
        Container(
          key: ValueKey('prompt$_index'),
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 4))],
          ),
          child: Column(
            children: [
              const Text('Переведи на армянский', style: TextStyle(color: AppColors.dusk, fontSize: 13)),
              const SizedBox(height: 4),
              Text(
                s.ru,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.plum),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: -.1, end: 0),
        const SizedBox(height: 14),
        // Answer line.
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: .35),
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
            decoration: BoxDecoration(
              color: AppColors.mint.withValues(alpha: .9),
              borderRadius: BorderRadius.circular(16),
            ),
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
