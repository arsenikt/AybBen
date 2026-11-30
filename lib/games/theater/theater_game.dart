import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../engine/mini_game_controller.dart';
import '../../engine/mini_game_level.dart';
import '../../engine/mini_game_registry.dart';
import '../../theater/play.dart';
import '../../theater/play_player.dart';
import '../yerevan_reaction/yerevan_reaction_game.dart';

/// Мини-игра «Спектакль»: анимированная история из Театра языка, затем проверка — вопросы по сюжету
/// и армянские слова спектакля уже без подсказок.
///
/// JSON: `{"type": "theater", "play": "mashtots"}`; `"checksOnly": true` — сразу к проверке.
class TheaterLevel extends MiniGameLevel {
  TheaterLevel.fromJson(Map<String, dynamic> json)
    : playId = json['play'] as String,
      checksOnly = json['checksOnly'] as bool? ?? false,
      super.fromJson({
        'untimed': true,
        'reward': 40,
        'topic': tr('Театр языка', 'Language Theatre'),
        'howTo': tr(
          'Смотрите историю, делайте ставки на поворотах, а в конце прочитайте армянские слова сами.',
          'Watch the story, place your bets at the turns, then read the Armenian words yourself.',
        ),
        ...json,
        if (json['title'] == null) 'title': TheaterData.instance?.byId(json['play'] as String)?.title.text ?? '',
      });

  @override
  String get type => 'theater';

  final String playId;
  final bool checksOnly;

  Play? get play => TheaterData.instance?.byId(playId);
}

final theaterDefinition = MiniGameDefinition<TheaterLevel>(
  type: 'theater',
  name: const L('Спектакль', 'Play'),
  parse: TheaterLevel.fromJson,
  builder: (level, controller) => TheaterGame(level: level, controller: controller),
);

/// Вопросы после спектакля: сначала авторские по сюжету, затем по словам (армянский → перевод).
/// Варианты перемешаны, у каждого вопроса ровно один верный.
List<Map<String, dynamic>> theaterCheckBeats(Play p, math.Random random) {
  Map<String, dynamic> beat(String prompt, List<String> options, String right, {String? say}) => {
    'kind': 'choice',
    'prompt': prompt,
    if (say != null) 'say': say,
    'options': [
      for (final o in [...options]..shuffle(random)) {'text': o, 'ok': o == right},
    ],
  };
  return [
    for (final c in p.checks) beat(c.q.text, c.options, c.options[c.a]),
    for (final w in p.words)
      beat(
        tr('Что значит «${w.hy}»?', 'What does «${w.hy}» mean?'),
        [
          w.meaning.text,
          ...([
            for (final o in p.words)
              if (o.meaning.text != w.meaning.text) o.meaning.text,
          ]..shuffle(random)).take(2),
        ],
        w.meaning.text,
        say: w.hy,
      ),
  ];
}

class TheaterGame extends StatefulWidget {
  const TheaterGame({super.key, required this.level, required this.controller});

  final TheaterLevel level;
  final MiniGameController controller;

  @override
  State<TheaterGame> createState() => _TheaterGameState();
}

class _TheaterGameState extends State<TheaterGame> {
  late bool _checks = widget.level.checksOnly;

  late final MiniGameLevel _quiz = MiniGameRegistry.parseLevel({
    'id': '${widget.level.id}.quiz',
    'type': yerevanReactionDefinition.type,
    'untimed': true,
    'host': 'char_mashtots',
    'hostName': tr('Маштоц', 'Mashtots'),
    'hostEmoji': '📜',
    'minAccuracy': .34,
    'beats': theaterCheckBeats(widget.level.play!, math.Random()),
  });

  void _onFinished() {
    final p = widget.level.play!;
    if (p.checks.isEmpty && p.words.isEmpty) {
      widget.controller.win();
    } else {
      setState(() => _checks = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.level.play;
    if (p == null) return Center(child: Text(tr('Спектакль не найден', 'Play not found')));
    if (_checks) return MiniGameRegistry.build(_quiz, widget.controller);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder:
              (context, _) => PlayPlayer(
                play: p,
                paused: widget.controller.status != GameStatus.playing,
                onFinished: _onFinished,
              ),
        ),
      ),
    );
  }
}
