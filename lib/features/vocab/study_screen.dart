import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/sfx.dart';
import '../../core/audio/voice.dart';
import '../../core/theme/app_theme.dart';
import '../../core/assets/app_assets.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/speak_button.dart';
import '../../course/course.dart';
import '../meta/player_state.dart';
import 'srs.dart';
import 'study_session.dart';
import 'vocab_state.dart';
import 'vocab_widgets.dart';
import '../../core/l10n/l10n.dart';

/// Plays one [StudySession]: every answer is graded and rescheduled right away
/// (so leaving early loses nothing), then a summary with XP.
class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key, required this.session, required this.title, this.background});

  final StudySession session;
  final String title;

  /// Background key (`bg_u_food`) — a topic's session plays on its scene.
  final String? background;

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  StudySession get _s => widget.session;
  final _shake = ShakeController();

  /// New memory state per word, for the summary.
  final Map<String, CardProgress> _results = {};
  final Map<String, VocabItem> _items = {};

  // Current exercise.
  VocabItem? _picked;
  bool _revealed = false;
  final List<String> _built = [];
  int _buildErrors = 0;
  bool _locked = false;

  bool _finished = false;
  int _xp = 0;

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _reset() {
    _picked = null;
    _revealed = false;
    _built.clear();
    _buildErrors = 0;
    _locked = false;
  }

  void _grade(Grade g) {
    final ex = _s.current;
    if (ex == null) return;
    final p = ref.read(vocabProvider.notifier).review(ex.item, g, practice: _s.practice);
    _results[ex.item.hy] = p;
    _items[ex.item.hy] = ex.item;
    _s.answer(g != Grade.again);
    _advance();
  }

  void _advance() {
    setState(_reset);
    if (_s.isDone) _finish();
  }

  void _finish() {
    final newCount = _s.newWords.where(_results.containsKey).length;
    _xp = math.min(80, newCount * 5 + _s.correctFirst * 2);
    if (_xp > 0) ref.read(playerProvider.notifier).recordPractice(_xp);
    SfxService.instance.play(Sfx.win);
    setState(() => _finished = true);
  }

  // --- answers -------------------------------------------------------------

  void _pick(Exercise ex, VocabItem o) {
    if (_picked != null || _locked) return;
    setState(() => _picked = o);
    // Picking the Armenian word: now hear it (a listening task shows and reads it by itself).
    if (ex.kind == ExerciseKind.reverse) VoiceService.instance.auto(ex.item.hy);
    if (o.hy == ex.item.hy) {
      SfxService.instance.play(Sfx.correct);
      _locked = true;
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted && identical(_s.current, ex)) _grade(Grade.good);
      });
    } else {
      SfxService.instance.play(Sfx.wrong);
      _shake.shake();
    }
  }

  void _tapTile(Exercise ex, int i) {
    if (_locked || _built.length >= ex.answer.length) return;
    if (ex.tiles[i] == ex.answer[_built.length]) {
      SfxService.instance.play(Sfx.tap);
      _place(ex);
    } else {
      SfxService.instance.play(Sfx.wrong);
      _shake.shake();
      setState(() => _buildErrors++);
    }
  }

  /// A hint places the next letter but counts as a mistake.
  void _hint(Exercise ex) {
    if (_locked || _built.length >= ex.answer.length) return;
    _buildErrors++;
    _place(ex);
  }

  /// Puts the next right letter; a finished word is graded by its mistakes.
  void _place(Exercise ex) {
    setState(() => _built.add(ex.answer[_built.length]));
    if (_built.length < ex.answer.length) return;
    _locked = true;
    final g = switch (_buildErrors) {
      0 => Grade.good,
      1 => Grade.hard,
      _ => Grade.again,
    };
    SfxService.instance.play(g == Grade.again ? Sfx.wrong : Sfx.correct);
    VoiceService.instance.auto(ex.item.hy);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && identical(_s.current, ex)) _grade(g);
    });
  }

  // --- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          ScreenBackdrop(
            asset: widget.background == null ? AppAssets.bgPath : AppAssets.background(widget.background!),
            dim: .76,
            soft: true,
          ),
          SafeArea(child: _finished ? _summary() : _play()),
          if (_finished) const ConfettiBurst(),
        ],
      ),
    );
  }

  Widget _play() {
    final ex = _s.current;
    if (ex == null) return const SizedBox.shrink();
    final pal = context.pal;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: tr('Закончить', 'Finish'),
                onPressed: () => _s.firstTry.isEmpty ? Navigator.pop(context) : _finish(),
                icon: const Icon(Icons.close_rounded, size: 28),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: _s.pos / _s.queue.length),
                    duration: const Duration(milliseconds: 300),
                    builder:
                        (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 12,
                          color: AppColors.mint,
                          backgroundColor: pal.track,
                        ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${_s.pos + 1}/${_s.queue.length}',
                style: TextStyle(fontWeight: FontWeight.w900, color: pal.text, shadows: pal.textShadow),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder:
                (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(.12, 0), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
            child: KeyedSubtree(
              key: ObjectKey(ex),
              child: Shake(
                controller: _shake,
                child: switch (ex.kind) {
                  ExerciseKind.intro => _intro(ex),
                  ExerciseKind.flip => _flip(ex),
                  ExerciseKind.choice || ExerciseKind.reverse => _choice(ex),
                  ExerciseKind.picture => _pictureChoice(ex),
                  ExerciseKind.build => _build(ex),
                  ExerciseKind.listen => _listen(ex),
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Shared frame: a label on top, the content, a bottom action area.
  Widget _frame({required String label, required Widget body, Widget? bottom}) {
    final pal = context.pal;
    return Column(
      children: [
        Glass(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          child: Text(
            label,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: pal.accentWarm, letterSpacing: .5),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(child: SingleChildScrollView(padding: const EdgeInsets.symmetric(horizontal: 20), child: body)),
        ),
        if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 18), child: bottom),
      ],
    );
  }

  // --- intro ---------------------------------------------------------------

  Widget _intro(Exercise ex) {
    return _frame(
      label: tr('НОВОЕ СЛОВО', 'NEW WORD'),
      body: SpeakOnShow(
        text: ex.item.hy,
        delay: const Duration(milliseconds: 300),
        child: _BigCard(item: ex.item, showTr: true, showRu: true, pictureSize: 170),
      ),
      bottom: Column(
        children: [
          JuicyButton(
            label: tr('ЗАПОМНИЛ', 'GOT IT'),
            icon: Icons.arrow_forward_rounded,
            expand: true,
            onTap: () {
              _s.answer(true);
              _advance();
            },
          ),
          TextButton(
            onPressed: () {
              ref.read(vocabProvider.notifier).review(ex.item, Grade.easy);
              _results[ex.item.hy] = ref.read(vocabProvider).cards[ex.item.hy]!;
              _items[ex.item.hy] = ex.item;
              _s.skipKnown();
              _advance();
            },
            child: Text(
              tr('Уже знаю это слово', 'I know this word'),
              style: TextStyle(color: context.pal.text, fontWeight: FontWeight.w800, shadows: context.pal.textShadow),
            ),
          ),
        ],
      ),
    );
  }

  // --- flashcard -----------------------------------------------------------

  Widget _flip(Exercise ex) {
    final p = ref.read(vocabProvider).cards[ex.item.hy];
    final now = DateTime.now();
    final keeps = _s.practice && p != null && !p.isDue(now);
    void reveal() {
      if (_revealed) return;
      setState(() => _revealed = true);
      if (ex.reversed) VoiceService.instance.auto(ex.item.hy);
    }

    return _frame(
      label: ex.reversed ? tr('КАК ЭТО ПО-АРМЯНСКИ?', 'HOW DO YOU SAY IT IN ARMENIAN?') : tr('ЧТО ЭТО ЗНАЧИТ?', 'WHAT DOES IT MEAN?'),
      body: GestureDetector(
        onTap: reveal,
        child: _FlipCard(
          revealed: _revealed,
          front: _BigCard(
            item: ex.item,
            showHy: !ex.reversed,
            showTr: false,
            showRu: ex.reversed,
            showPicture: ex.reversed,
            footer: tr('Вспомни и нажми на карточку', 'Recall it, then tap the card'),
          ),
          back: _BigCard(item: ex.item, showTr: true, showRu: true, pictureSize: 130),
        ),
      ),
      bottom:
          _revealed
              ? Row(
                children: [
                  for (final g in Grade.values) ...[
                    if (g != Grade.again) const SizedBox(width: 8),
                    Expanded(
                      child: _GradeButton(
                        grade: g,
                        // Drilling a not-yet-due word: a right answer keeps its schedule.
                        wait:
                            keeps && g != Grade.again
                                ? tr('как было', 'as before')
                                : Srs.wait(Srs.review(p, g, now).due.difference(now)),
                        onTap: () {
                          SfxService.instance.play(g == Grade.again ? Sfx.wrong : Sfx.correct);
                          _grade(g);
                        },
                      ),
                    ),
                  ],
                ],
              ).animate().fadeIn(duration: 200.ms).slideY(begin: .3, end: 0)
              : JuicyButton(label: tr('ПОКАЗАТЬ ОТВЕТ', 'SHOW ANSWER'), icon: Icons.flip_rounded, expand: true, onTap: reveal),
    );
  }

  // --- choices ---------------------------------------------------------------

  Widget _choice(Exercise ex) {
    final reverse = ex.kind == ExerciseKind.reverse;
    final wrong = _picked != null && _picked!.hy != ex.item.hy;
    return _frame(
      label: reverse ? tr('ВЫБЕРИ ПО-АРМЯНСКИ', 'PICK THE ARMENIAN') : tr('ВЫБЕРИ ПЕРЕВОД', 'PICK THE TRANSLATION'),
      body: Column(
        children: [
          if (reverse) ...[
            WordPicture(ex.item, size: 130).animate().scaleXY(begin: .6, end: 1, curve: Curves.easeOutBack),
            const SizedBox(height: 8),
            _Caption(ex.item.ru, size: 28),
          ] else ...[
            _Prompt(item: ex.item),
          ],
          const SizedBox(height: 20),
          for (final o in ex.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OptionButton(
                text: reverse ? o.hy : o.ru,
                sub: reverse && _picked != null ? o.ru : null,
                big: reverse,
                state: _optionState(ex, o),
                onTap: () => _pick(ex, o),
              ),
            ),
        ],
      ),
      bottom: wrong ? _nextAfterMistake() : null,
    );
  }

  Widget _pictureChoice(Exercise ex) {
    final wrong = _picked != null && _picked!.hy != ex.item.hy;
    return _frame(
      label: tr('НАЙДИ КАРТИНКУ', 'FIND THE PICTURE'),
      body: Column(
        children: [
          _Prompt(item: ex.item),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, box) {
              final w = math.min((box.maxWidth - 14) / 2, 190.0);
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                alignment: WrapAlignment.center,
                children: [
                  for (final o in ex.options)
                    SizedBox(
                      width: w,
                      height: w * .95,
                      child: _PictureOption(
                        item: o,
                        state: _optionState(ex, o),
                        showLabel: _picked != null,
                        onTap: () => _pick(ex, o),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      bottom: wrong ? _nextAfterMistake() : null,
    );
  }

  /// Listening: the word is only heard; it shows up once answered.
  Widget _listen(Exercise ex) {
    final wrong = _picked != null && _picked!.hy != ex.item.hy;
    return _frame(
      label: tr('ПОСЛУШАЙ И ВЫБЕРИ ПЕРЕВОД', 'LISTEN AND PICK THE TRANSLATION'),
      body: Column(
        children: [
          SpeakOnShow(
            text: ex.item.hy,
            delay: const Duration(milliseconds: 300),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child:
                  _picked == null
                      ? Column(
                        key: const ValueKey('ear'),
                        children: [
                          SpeakButton(ex.item.hy, size: 110),
                          const SizedBox(height: 10),
                          Text(
                            tr('Нажми, чтобы послушать ещё раз', 'Tap to listen again'),
                            style: TextStyle(
                              color: context.pal.text,
                              fontWeight: FontWeight.w700,
                              shadows: context.pal.textShadow,
                            ),
                          ),
                        ],
                      )
                      : _Prompt(key: const ValueKey('word'), item: ex.item),
            ),
          ),
          const SizedBox(height: 20),
          for (final o in ex.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OptionButton(text: o.ru, state: _optionState(ex, o), onTap: () => _pick(ex, o)),
            ),
        ],
      ),
      bottom: wrong ? _nextAfterMistake() : null,
    );
  }

  bool? _optionState(Exercise ex, VocabItem o) {
    if (_picked == null) return null;
    if (o.hy == ex.item.hy) return true;
    if (o.hy == _picked!.hy) return false;
    return null;
  }

  Widget _nextAfterMistake() => JuicyButton(
    label: tr('ДАЛЬШЕ', 'NEXT'),
    icon: Icons.arrow_forward_rounded,
    expand: true,
    gradient: AppGradients.red,
    shadow: const Color(0xFF7A1820),
    textColor: Colors.white,
    onTap: () => _grade(Grade.again),
  ).animate().fadeIn(duration: 200.ms);

  // --- build ---------------------------------------------------------------

  Widget _build(Exercise ex) {
    final answer = ex.answer;
    final complete = _built.length == answer.length;
    final used = <int>{};
    // Tiles already placed are greyed out (first matching unused tile per letter).
    for (final letter in _built) {
      final i = Iterable<int>.generate(
        ex.tiles.length,
      ).firstWhere((i) => !used.contains(i) && ex.tiles[i] == letter, orElse: () => -1);
      if (i >= 0) used.add(i);
    }
    final pal = context.pal;
    return _frame(
      label: tr('СОБЕРИ СЛОВО', 'SPELL THE WORD'),
      body: Column(
        children: [
          WordPicture(ex.item, size: 120).animate().scaleXY(begin: .6, end: 1, curve: Curves.easeOutBack),
          const SizedBox(height: 6),
          _Caption(ex.item.ru, size: 26),
          const SizedBox(height: 16),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < answer.length; i++)
                Container(
                  width: 42,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        i < _built.length
                            ? (complete
                                ? (_buildErrors == 0 ? AppColors.mint : AppColors.apricotLight)
                                : AppColors.cream)
                            : pal.glassStrong,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: i == _built.length ? AppColors.gold : pal.outlineStrong, width: 2),
                  ),
                  child: Text(
                    i < _built.length ? _built[i] : '',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.plum),
                  ),
                ),
            ],
          ),
          if (ex.item.tr.isNotEmpty && (_buildErrors > 0 || complete))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                ex.item.tr,
                style: TextStyle(
                  fontSize: 17,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w600,
                  color: pal.text,
                  shadows: pal.textShadow,
                ),
              ),
            ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < ex.tiles.length; i++)
                Opacity(
                  opacity: used.contains(i) ? .25 : 1,
                  child: GestureDetector(
                    onTap: used.contains(i) || complete ? null : () => _tapTile(ex, i),
                    child: LetterTile(letter: ex.tiles[i], size: 58),
                  ),
                ),
            ],
          ),
        ],
      ),
      bottom:
          complete
              ? null
              : TextButton.icon(
                onPressed: () => _hint(ex),
                icon: Icon(Icons.lightbulb_outline_rounded, color: pal.accent),
                label: Text(
                  tr('Подсказать букву', 'Reveal a letter'),
                  style: TextStyle(color: pal.text, fontWeight: FontWeight.w800, shadows: pal.textShadow),
                ),
              ),
    );
  }

  // --- summary -------------------------------------------------------------

  Widget _summary() {
    final now = DateTime.now();
    final learned = _s.newWords.where(_results.containsKey).length;
    final entries = _results.entries.toList()..sort((a, b) => a.value.due.compareTo(b.value.due));
    final pal = context.pal;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            children: [
              Text(
                tr('Сессия завершена!', 'Session complete!'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: pal.text, shadows: pal.textShadow),
              ).animate().fadeIn().scaleXY(begin: .8, end: 1, curve: Curves.easeOutBack),
              const SizedBox(height: 4),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700, shadows: pal.textShadow),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat(
                    value: '${_results.length}',
                    label: plural(_results.length, tr('слово', 'word'), tr('слова', 'words'), tr('слов', 'words')),
                    icon: 'ico_books',
                  ),
                  _Stat(value: '$learned', label: tr('новых', 'new'), icon: 'ico_bulb'),
                  _Stat(value: '${(_s.accuracy * 100).round()}%', label: tr('с первого раза', 'first try'), icon: 'ico_check'),
                  _Stat(value: '+$_xp', label: 'XP', icon: 'ico_star'),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                tr('Когда повторим', 'Next review'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: pal.accent, shadows: pal.textShadow),
              ),
              const SizedBox(height: 8),
              for (final e in entries)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: pal.glassStrong,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (_s.firstTry[e.key] ?? true) ? pal.outline : AppColors.danger.withValues(alpha: .7),
                    ),
                  ),
                  child: Row(
                    children: [
                      WordPicture(_items[e.key]!, size: 52),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.key, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: pal.text)),
                            Text(
                              _items[e.key]!.ru,
                              style: TextStyle(fontWeight: FontWeight.w600, color: pal.accentWarm),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          StrengthMeter(strength: e.value.strength),
                          const SizedBox(height: 4),
                          Text(
                            Srs.dueLabel(e.value, now),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: pal.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
          child: JuicyButton(
            label: tr('ГОТОВО', 'DONE'),
            icon: Icons.check_rounded,
            expand: true,
            onTap: () => Navigator.pop(context),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

/// The cream study card: big picture, the word, transliteration, translation.
class _BigCard extends StatelessWidget {
  const _BigCard({
    required this.item,
    this.showHy = true,
    this.showTr = true,
    this.showRu = true,
    this.showPicture = true,
    this.pictureSize = 150,
    this.footer,
  });

  final VocabItem item;
  final bool showHy, showTr, showRu, showPicture;
  final double pictureSize;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 260),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.gold, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 10))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showPicture) ...[
            WordPicture(
              item,
              size: pictureSize,
            ).animate().scaleXY(begin: .4, end: 1, duration: 380.ms, curve: Curves.easeOutBack),
            const SizedBox(height: 10),
          ],
          if (showHy)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.hy,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: item.hy.length > 14 ? 32 : 46,
                  fontWeight: FontWeight.w900,
                  color: AppColors.plum,
                  height: 1.1,
                ),
              ),
            ),
          if (showTr && item.tr.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                item.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, fontStyle: FontStyle.italic, color: AppColors.dusk),
              ),
            ),
          if (showHy) Padding(padding: const EdgeInsets.only(top: 8), child: SpeakButton(item.hy)),
          if (showRu && (showHy || showTr))
            const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(color: AppColors.tuff)),
          if (showRu)
            Text(
              item.ru,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.pomegranate),
            ),
          if (footer != null) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.touch_app_rounded, color: AppColors.dusk, size: 18),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(footer!, style: const TextStyle(color: AppColors.dusk, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 3D flip between the question and the answer side.
class _FlipCard extends StatelessWidget {
  const _FlipCard({required this.revealed, required this.front, required this.back});

  final bool revealed;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: revealed ? 1 : 0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOut,
      builder: (context, t, _) {
        final showBack = t > .5;
        final angle = t * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform:
              Matrix4.identity()
                ..setEntry(3, 2, .0012)
                ..rotateY(showBack ? angle - math.pi : angle),
          child: showBack ? back : front,
        );
      },
    );
  }
}

/// Armenian word as a question, with its transliteration.
class _Prompt extends StatelessWidget {
  const _Prompt({super.key, required this.item});

  final VocabItem item;

  @override
  Widget build(BuildContext context) {
    return SpeakOnShow(
      text: item.hy,
      delay: const Duration(milliseconds: 250),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.gold, width: 3),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.hy,
                style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: AppColors.plum, height: 1.1),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.tr.isNotEmpty)
                  Flexible(
                    child: Text(
                      item.tr,
                      style: const TextStyle(fontSize: 18, fontStyle: FontStyle.italic, color: AppColors.dusk),
                    ),
                  ),
                const SizedBox(width: 10),
                SpeakButton(item.hy, size: 40),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 250.ms).scaleXY(begin: .9, end: 1);
  }
}

Color _stateColor(bool? state) => switch (state) {
  true => AppColors.mintDeep,
  false => AppColors.danger,
  null => AppColors.cream,
};

/// Cream answer pieces: a white rim on the dark theme, a gold one on the light (white would vanish).
Color _pieceBorder(AppPalette pal, bool? state) =>
    state != null || pal.isDark ? Colors.white.withValues(alpha: .75) : AppColors.goldDeep.withValues(alpha: .5);

/// A big line of text right on the backdrop (a translation to find or to build).
class _Caption extends StatelessWidget {
  const _Caption(this.text, {required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Glass(
      strong: true,
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: pal.text),
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, required this.onTap, this.sub, this.big = false});

  final String text;
  final String? sub;
  final bool big;
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = state == null ? AppColors.ink : Colors.white;
    final pal = context.pal;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: _stateColor(state),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _pieceBorder(pal, state), width: 2),
          boxShadow: [BoxShadow(color: pal.shadow, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: big ? 26 : 20, fontWeight: FontWeight.w900, color: fg),
            ),
            if (sub != null) Text(sub!, style: TextStyle(fontSize: 13, color: fg.withValues(alpha: .8))),
          ],
        ),
      ),
    );
  }
}

class _PictureOption extends StatelessWidget {
  const _PictureOption({required this.item, required this.state, required this.showLabel, required this.onTap});

  final VocabItem item;
  final bool? state;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _stateColor(state),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: state == null ? AppColors.gold : Colors.white, width: 3),
          boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 10, offset: const Offset(0, 5))],
        ),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, b) => Center(child: WordPicture(item, size: math.min(b.maxWidth, b.maxHeight))),
              ),
            ),
            if (showLabel)
              Text(
                item.ru,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w900, color: state == null ? AppColors.plum : Colors.white),
              ),
          ],
        ),
      ),
    );
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({required this.grade, required this.wait, required this.onTap});

  final Grade grade;
  final String wait;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Deep fills so the white labels stay readable.
    final color = switch (grade) {
      Grade.again => const Color(0xFFD23C44),
      Grade.hard => const Color(0xFFD27A22),
      Grade.good => AppColors.mintDeep,
      Grade.easy => const Color(0xFF3582BD),
    };
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  grade.label,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white),
                ),
              ),
              Text(wait, style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final String icon;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: pal.glassStrong,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: pal.outline),
        ),
        child: Column(
          children: [
            ArtIcon(icon, size: 34),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: pal.accent)),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: pal.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
