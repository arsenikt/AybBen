import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/voice.dart';
import '../../core/l10n/l10n.dart';
import '../../core/widgets/routes.dart';
import '../../core/widgets/speak_button.dart';
import '../../engine/difficulty.dart';
import '../../engine/mini_game_host.dart';
import '../../engine/mini_game_registry.dart';
import '../../theater/play.dart';
import '../../theater/play_player.dart';
import '../../theater/stage_view.dart';
import '../meta/player_state.dart';
import '../vocab/vocab_state.dart';

// Театр всегда «ночной», как зрительный зал: оформление не зависит от светлой и тёмной темы.
const _panel = Color(0xE62A1B45);

/// «Река языка»: спектакли по порядку эпох. Поставленные открываются, остальные объявлены.
class TheaterScreen extends ConsumerWidget {
  const TheaterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = TheaterData.instance;
    final stars = ref.watch(playerProvider.select((p) => p.lessonStars));
    final entries = <(int, Object)>[
      for (final p in data?.plays ?? const <Play>[]) (p.number, p),
      for (final p in data?.upcoming ?? const <PlayStub>[]) (p.number, p),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final seen = data?.plays.where((p) => (stars[theaterLessonId(p.id)] ?? 0) > 0).length ?? 0;
    return Scaffold(
      backgroundColor: kStageNight,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            Row(
              children: [
                IconButton.filledTonal(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('Театр языка', 'Language Theatre'),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
              child: Text(
                tr(
                  'Река языка: от древних крепостей до смартфонов. Каждая история объясняет, откуда в армянском взялись его буквы и слова. '
                      'Просмотрено: $seen из ${entries.length}.',
                  'The river of a language, from ancient fortresses to smartphones. Each story shows where Armenian got its letters and words. '
                      'Watched: $seen of ${entries.length}.',
                ),
                style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.35),
              ),
            ),
            for (var i = 0; i < entries.length; i++)
              _RiverStep(
                first: i == 0,
                last: i == entries.length - 1,
                lit: entries[i].$2 is Play,
                done: entries[i].$2 is Play && (stars[theaterLessonId((entries[i].$2 as Play).id)] ?? 0) > 0,
                child: switch (entries[i].$2) {
                  final Play p => _PlayCard(play: p, stars: stars[theaterLessonId(p.id)] ?? 0),
                  final PlayStub s => _StubCard(stub: s),
                  _ => const SizedBox.shrink(),
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Отрезок реки слева от карточки.
class _RiverStep extends StatelessWidget {
  const _RiverStep({required this.child, required this.first, required this.last, required this.lit, required this.done});

  final Widget child;
  final bool first, last, lit, done;

  @override
  Widget build(BuildContext context) {
    final water = Container(width: 4, color: const Color(0xFF4E86B8));
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Expanded(child: first ? const SizedBox.shrink() : water),
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? kStageGold : (lit ? const Color(0xFF7FB7D9) : kStageNight),
                    border: Border.all(color: const Color(0xFF7FB7D9), width: 3),
                  ),
                ),
                Expanded(child: last ? const SizedBox.shrink() : water),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: child)),
        ],
      ),
    );
  }
}

class _PlayCard extends StatelessWidget {
  const _PlayCard({required this.play, required this.stars});

  final Play play;
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(fadeRoute(PlayDetailScreen(play: play))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            height: 190,
            color: _panel,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (play.poster != null) StageView.asset(play.poster!, fit: BoxFit.cover),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x221E1230), Color(0xF21E1230)],
                      stops: [.2, 1],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${play.number} · ${play.era.text}',
                        style: const TextStyle(color: kStageGold, fontWeight: FontWeight.w800, fontSize: 12.5),
                      ),
                      Text(
                        play.title.text,
                        maxLines: 2,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19, height: 1.15),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: kStageGold),
                          const Spacer(),
                          Text(
                            tr('${play.words.length} слова · ${play.duration.round()} с', '${play.words.length} words · ${play.duration.round()} s'),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StubCard extends StatelessWidget {
  const _StubCard({required this.stub});

  final PlayStub stub;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _panel.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white12),
    ),
    child: Row(
      children: [
        Text(stub.emoji, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${stub.number} · ${stub.era.text}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              Text(stub.title.text, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w800, fontSize: 15)),
            ],
          ),
        ),
        Text(tr('скоро', 'soon'), style: const TextStyle(color: Colors.white38, fontSize: 12)),
      ],
    ),
  );
}

/// Карточка спектакля: описание, слова и три режима.
class PlayDetailScreen extends ConsumerWidget {
  const PlayDetailScreen({super.key, required this.play});

  final Play play;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stars = ref.watch(playerProvider.select((p) => p.lessonStars[theaterLessonId(play.id)] ?? 0));
    void run({bool checksOnly = false}) =>
        Navigator.of(context).push(fadeRoute(TheaterRunScreen(play: play, checksOnly: checksOnly)));
    return Scaffold(
      backgroundColor: kStageNight,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (play.poster != null) Opacity(opacity: .3, child: StageView.asset(play.poster!, fit: BoxFit.cover)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton.filledTonal(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                Text(play.emoji, style: const TextStyle(fontSize: 42)),
                Text(
                  play.title.text,
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1.15),
                ),
                const SizedBox(height: 6),
                Text(play.tagline.text, style: const TextStyle(color: kStageGold, fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text(play.summary.text, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4)),
                const SizedBox(height: 18),
                _ModeButton(
                  icon: Icons.play_arrow_rounded,
                  title: tr('Смотреть спектакль', 'Watch the play'),
                  sub: tr('Со ставками на поворотах и проверкой в конце', 'With bets at the turns and a quiz at the end'),
                  onTap: run,
                ),
                _ModeButton(
                  icon: Icons.menu_book_rounded,
                  title: tr('Разбор по шагам', 'Step by step'),
                  sub: tr('Каждая сцена с пояснением', 'Every scene with an explanation'),
                  onTap: () => Navigator.of(context).push(fadeRoute(PlayBreakdownScreen(play: play))),
                ),
                _ModeButton(
                  icon: Icons.quiz_rounded,
                  title: tr('Проверка', 'Quiz'),
                  sub:
                      stars > 0
                          ? tr('Лучший результат: $stars ★ из 3', 'Best result: $stars ★ of 3')
                          : tr('Сюжет и армянские слова без подсказок', 'The story and the Armenian words, no hints'),
                  onTap: () => run(checksOnly: true),
                ),
                const SizedBox(height: 10),
                Text(
                  tr('СЛОВА СПЕКТАКЛЯ', 'WORDS OF THE PLAY'),
                  style: const TextStyle(color: kStageGold, fontWeight: FontWeight.w900, letterSpacing: 1.4, fontSize: 13),
                ),
                const SizedBox(height: 8),
                for (final w in play.words)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(16)),
                    child: Row(
                      children: [
                        Text(w.emoji ?? '📜', style: const TextStyle(fontSize: 24)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(w.hy, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                              Text('${w.tr} · ${w.meaning.text}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                            ],
                          ),
                        ),
                        if (VoiceService.instance.has(w.hy)) SpeakButton(w.hy, size: 40),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.icon, required this.title, required this.sub, required this.onTap});

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: _panel,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kStageGold.withValues(alpha: .7), width: 1.5),
          ),
          child: Row(
            children: [
              CircleAvatar(backgroundColor: kStageGold, foregroundColor: kStageNight, child: Icon(icon)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white54),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Спектакль как мини-игра (тот же хост, что в уроках): интро, награды, звёзды. Слова пройденного
/// спектакля уходят в повторение «Словаря».
class TheaterRunScreen extends ConsumerWidget {
  const TheaterRunScreen({super.key, required this.play, this.checksOnly = false});

  final Play play;
  final bool checksOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = MiniGameRegistry.parseLevel({
      'id': '${theaterLessonId(play.id)}${checksOnly ? '.checks' : ''}',
      'type': 'theater',
      'play': play.id,
      'checksOnly': checksOnly,
      'title': play.title.text,
      if (play.poster != null) 'background': 'assets/${play.poster}',
    });
    // Только чтение: смена звёзд после победы не должна перестраивать идущую игру.
    final done = (ref.read(playerProvider).lessonStars[theaterLessonId(play.id)] ?? 0) > 0;
    void close() => Navigator.of(context).maybePop();
    return Scaffold(
      backgroundColor: kStageNight,
      body: Stack(
        children: [
          MiniGameHost(
            key: ValueKey(level.id),
            level: level,
            feedIndex: 0,
            active: true,
            completed: done,
            difficulty: Difficulty.standard,
            skipLabel: tr('К театру', 'Back'),
            topInset: 48,
            swipeHint: false,
            onResult: (r, replay) {
              if (r.won) ref.read(vocabProvider.notifier).importLearned([for (final w in play.words) w.hy]);
              return ref.read(playerProvider.notifier).recordTheater(play.id, r, replay: replay);
            },
            onNext: close,
            onSkip: close,
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: IconButton.filledTonal(onPressed: close, icon: const Icon(Icons.close_rounded)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Разбор: сцена крутится по кругу, под ней пояснение и ответы на ставки.
class PlayBreakdownScreen extends StatefulWidget {
  const PlayBreakdownScreen({super.key, required this.play});

  final Play play;

  @override
  State<PlayBreakdownScreen> createState() => _PlayBreakdownScreenState();
}

class _PlayBreakdownScreenState extends State<PlayBreakdownScreen> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final beats = widget.play.beats;
    final b = beats[_i];
    return Scaffold(
      backgroundColor: kStageNight,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
              child: Row(
                children: [
                  IconButton.filledTonal(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${tr('Разбор', 'Step by step')} · ${_i + 1}/${beats.length}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 6,
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 15,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: PlayPlayer(key: ValueKey('bd$_i'), play: widget.play, startBeat: _i, singleBeat: true),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: ListView(
                key: ValueKey('note$_i'),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                children: [
                  if (b.note.text.isNotEmpty)
                    Text(b.note.text, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4)),
                  for (var k = 0; k < b.choices.length; k++) ...[
                    const SizedBox(height: 10),
                    ChoiceCard(index: k, choice: b.choices[k], scale: .85, mark: b.choices[k].ok),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                      child: RichCaption(b.choices[k].react.text, size: 13.5, weight: FontWeight.w600, align: TextAlign.left),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _i > 0 ? () => setState(() => _i--) : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: Text(tr('Назад', 'Back')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _i + 1 < beats.length ? () => setState(() => _i++) : () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: Text(_i + 1 < beats.length ? tr('Дальше', 'Next') : tr('Готово', 'Done')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
