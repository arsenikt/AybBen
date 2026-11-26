import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/speak_button.dart';
import '../../course/course.dart';
import '../../data/armenian_alphabet.dart';
import 'srs.dart';
import 'vocab_state.dart';
import 'vocab_widgets.dart';
import '../../core/l10n/l10n.dart';

const _deckEmojis = ['📒', '📕', '📗', '📘', '📙', '⭐', '❤️', '🔥', '🧠', '🍎', '✈️', '💼', '🏠', '🎵', '⚽', '🎓'];

/// Create (no [deck]) or rename a user dictionary. Returns the deck id.
Future<String?> showDeckEditor(BuildContext context, WidgetRef ref, {UserDeck? deck}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _DeckEditor(deck: deck),
  );
}

class _DeckEditor extends ConsumerStatefulWidget {
  const _DeckEditor({this.deck});

  final UserDeck? deck;

  @override
  ConsumerState<_DeckEditor> createState() => _DeckEditorState();
}

class _DeckEditorState extends ConsumerState<_DeckEditor> {
  late final _title = TextEditingController(text: widget.deck?.title ?? '');
  late String _emoji = widget.deck?.emoji ?? _deckEmojis.first;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final n = ref.read(vocabProvider.notifier);
    final d = widget.deck;
    if (d == null) {
      Navigator.pop(context, n.createDeck(title, emoji: _emoji));
    } else {
      n.editDeck(d.id, title: title, emoji: _emoji);
      Navigator.pop(context, d.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.deck == null ? tr('Новый словарь', 'New dictionary') : tr('Словарь', 'Dictionary'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 30,
            decoration: InputDecoration(labelText: tr('Название', 'Name'), hintText: tr('Например: «Для поездки»', 'For example: “For my trip”')),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in _deckEmojis)
                GestureDetector(
                  onTap: () => setState(() => _emoji = e),
                  child: Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: e == _emoji ? AppColors.gold : context.pal.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 26)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            child: Text(
              widget.deck == null ? tr('Создать', 'Create') : tr('Сохранить', 'Save'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

/// Filling a user dictionary: whole topics, single words found by search, or
/// the player's own words.
class AddWordsScreen extends ConsumerStatefulWidget {
  const AddWordsScreen({super.key, required this.deckId});

  final String deckId;

  @override
  ConsumerState<AddWordsScreen> createState() => _AddWordsScreenState();
}

class _AddWordsScreenState extends ConsumerState<AddWordsScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(vocabLibraryProvider);
    final deck = ref.watch(vocabProvider).deck(widget.deckId);
    if (lib == null || deck == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final n = ref.read(vocabProvider.notifier);
    final results = lib.search(_query.text);
    final pal = context.pal;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: pal.sheet,
        title: Text(
          '${deck.emoji} ${deck.title} · ${deck.items.length}',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.plum,
        onPressed: () => showCustomWordSheet(context, ref, deckId: widget.deckId),
        icon: const Icon(Icons.edit_rounded),
        label: Text(tr('Своё слово', 'My own word'), style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: tr('Найти слово: по-армянски, латиницей или по-русски', 'Find a word: Armenian, Latin or English'),
              filled: true,
              fillColor: pal.surfaceMuted,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          if (_query.text.trim().isNotEmpty) ...[
            if (results.isEmpty)
              Padding(
                padding: EdgeInsets.all(24),
                child: Text(tr('Ничего не нашлось — добавь его как своё слово', 'Nothing found. Add it as your own word'), textAlign: TextAlign.center),
              ),
            for (final w in results.take(60))
              _PickRow(
                item: w,
                added: deck.contains(w.hy),
                onToggle: () => deck.contains(w.hy) ? n.removeFromDeck(deck.id, w.hy) : n.addToDeck(deck.id, w),
              ),
          ] else ...[
            Text(tr('Целые темы', 'Whole topics'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: pal.accent)),
            const SizedBox(height: 8),
            for (final t in lib.topicDecks)
              Builder(
                builder: (context) {
                  final missing = t.items.where((w) => !deck.contains(w.hy)).toList();
                  return Card(
                    color: pal.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: pal.outline),
                    ),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: UnitBadge(unit: t.unit!, size: 44),
                      title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                        tr('${t.subtitle} · ${t.items.length} ${plural(t.items.length, 'слово', 'слова', 'слов')}', '${t.subtitle} · ${t.items.length} ${enPlural(t.items.length, 'word', 'words')}'),
                      ),
                      trailing:
                          missing.isEmpty
                              ? Icon(Icons.check_circle_rounded, color: pal.success)
                              : IconButton.filledTonal(
                                tooltip: tr('Добавить всю тему', 'Add the whole topic'),
                                icon: const Icon(Icons.add_rounded),
                                onPressed: () {
                                  for (final w in missing) {
                                    n.addToDeck(deck.id, w);
                                  }
                                  ScaffoldMessenger.of(
                                    context,
                                  ).showSnackBar(SnackBar(content: Text(tr('+${missing.length} из темы «${t.title}»', '+${missing.length} from “${t.title}”'))));
                                },
                              ),
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.item, required this.added, required this.onToggle});

  final VocabItem item;
  final bool added;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: added ? AppColors.mint.withValues(alpha: .7) : pal.outline),
      ),
      child: Row(
        children: [
          WordPicture(item, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.hy, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: pal.text)),
                Text(item.ru, style: TextStyle(fontWeight: FontWeight.w600, color: pal.accentWarm)),
              ],
            ),
          ),
          SpeakButton(item.hy, size: 36),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            onPressed: onToggle,
            icon: Icon(added ? Icons.check_rounded : Icons.add_rounded, color: added ? pal.success : null),
          ),
        ],
      ),
    );
  }
}

/// The player's own word: Armenian, transliteration, translation and a picture
/// from the course's 3D icon set.
Future<void> showCustomWordSheet(BuildContext context, WidgetRef ref, {required String deckId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _CustomWordSheet(deckId: deckId),
  );
}

class _CustomWordSheet extends ConsumerStatefulWidget {
  const _CustomWordSheet({required this.deckId});

  final String deckId;

  @override
  ConsumerState<_CustomWordSheet> createState() => _CustomWordSheetState();
}

class _CustomWordSheetState extends ConsumerState<_CustomWordSheet> {
  final _hy = TextEditingController();
  final _tr = TextEditingController();
  final _ru = TextEditingController();
  String? _emoji;

  @override
  void dispose() {
    _hy.dispose();
    _tr.dispose();
    _ru.dispose();
    super.dispose();
  }

  bool get _valid => _hy.text.trim().isNotEmpty && _ru.text.trim().isNotEmpty;

  void _type(String letter) {
    final sel = _hy.selection;
    final t = _hy.text;
    final at = sel.isValid ? sel.start : t.length;
    final end = sel.isValid ? sel.end : t.length;
    _hy.value = TextEditingValue(
      text: t.replaceRange(at, end, letter),
      selection: TextSelection.collapsed(offset: at + letter.length),
    );
    setState(() {});
  }

  void _save() {
    if (!_valid) return;
    final item = VocabItem(hy: _hy.text.trim(), tr: _tr.text.trim(), ru: _ru.text.trim(), emoji: _emoji);
    ref.read(vocabProvider.notifier).addToDeck(widget.deckId, item);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('«${item.hy}» добавлено', '“${item.hy}” added'))));
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(vocabLibraryProvider);
    // Every picture the course has a 3D icon for.
    final emojis =
        <String>{
          for (final w in lib?.course.allWords ?? const <VocabItem>[])
            if (w.emoji != null) w.emoji!,
        }.toList();
    final preview = VocabItem(hy: _hy.text.isEmpty ? '?' : _hy.text, ru: _ru.text, emoji: _emoji);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  WordPicture(preview, size: 72),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(tr('Своё слово', 'My own word'), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hy,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                decoration: InputDecoration(labelText: tr('По-армянски *', 'In Armenian *')),
              ),
              const SizedBox(height: 6),
              // No Armenian keyboard installed? Tap the letters.
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final l in armenianAlphabet)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: GestureDetector(
                          onTap: () => _type(l.lower),
                          child: LetterTile(letter: l.lower, size: 42),
                        ),
                      ),
                  ],
                ),
              ),
              TextField(
                controller: _tr,
                decoration: InputDecoration(labelText: tr('Транслитерация (необязательно)', 'Transliteration (optional)')),
              ),
              TextField(
                controller: _ru,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: tr('Перевод *', 'Translation *')),
              ),
              const SizedBox(height: 14),
              Text(tr('Картинка', 'Picture'), style: TextStyle(fontWeight: FontWeight.w900, color: context.pal.accent)),
              const SizedBox(height: 6),
              SizedBox(
                height: 132,
                child: GridView.builder(
                  scrollDirection: Axis.horizontal,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                  ),
                  itemCount: emojis.length,
                  itemBuilder:
                      (context, i) => GestureDetector(
                        onTap: () => setState(() => _emoji = _emoji == emojis[i] ? null : emojis[i]),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: emojis[i] == _emoji ? AppColors.gold : context.pal.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: WordIcon(emojis[i], size: 52),
                        ),
                      ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _valid ? _save : null,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(tr('Добавить в словарь', 'Add to dictionary'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
