import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/speak_button.dart';
import '../../course/course.dart';
import 'srs.dart';
import 'vocab_state.dart';
import '../../core/l10n/l10n.dart';

/// A word's picture, big: its 3D icon, or for phrases and icon-less words the
/// first letter carved on a tuff tile.
class WordPicture extends StatelessWidget {
  const WordPicture(this.item, {super.key, this.size = 96});

  final VocabItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final e = item.emoji;
    if (e != null && e.isNotEmpty) return WordIcon(e, size: size);
    final first = item.hy.isEmpty ? '?' : graphemeHead(item.hy).toUpperCase();
    return LetterTile(letter: first, size: size * .86);
  }
}

String graphemeHead(String s) => s.startsWith('ու') || s.startsWith('Ու') ? s.substring(0, 2) : s.substring(0, 1);

/// Colour of each memory strength, from "new" grey to "forever" gold (reads on both themes).
Color strengthColor(Strength s) => switch (s) {
  Strength.fresh => const Color(0xFF9A8AA0),
  Strength.learning => AppColors.apricot,
  Strength.familiar => AppColors.sky,
  Strength.learned => AppColors.mint,
  Strength.mastered => AppColors.gold,
};

/// Four little bars: how firmly the word is remembered.
class StrengthMeter extends StatelessWidget {
  const StrengthMeter({super.key, required this.strength, this.width = 44, this.height = 6, this.track});

  final Strength strength;
  final double width;
  final double height;

  /// Colour of the empty segments (darker on cream cards); the theme's track by default.
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final c = strengthColor(strength);
    final empty = track ?? context.pal.track;
    return SizedBox(
      width: width,
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: i < strength.bars ? c : empty,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Dictionary card for grids: large picture on top, the word, translation, strength.
class WordTile extends StatelessWidget {
  const WordTile({super.key, required this.item, this.progress, this.favorite = false, this.onTap, this.iconSize = 78});

  final VocabItem item;
  final CardProgress? progress;
  final bool favorite;
  final VoidCallback? onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final strength = progress?.strength ?? Strength.fresh;
    final dark = context.pal.isDark;
    return Material(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      shadowColor: dark ? Colors.black54 : const Color(0x663A2352),
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color:
                  strength == Strength.fresh
                      ? (dark ? Colors.transparent : AppColors.goldDeep.withValues(alpha: .35))
                      : strengthColor(strength).withValues(alpha: .9),
              width: 3,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(child: Center(child: WordPicture(item, size: iconSize))),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.hy,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                        height: 1.1,
                      ),
                    ),
                  ),
                  Text(
                    item.ru,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.pomegranate),
                  ),
                  const SizedBox(height: 6),
                  StrengthMeter(strength: strength, width: 60, height: 5, track: const Color(0x223A2352)),
                ],
              ),
              if (favorite) const Positioned(top: 0, right: 0, child: ArtIcon('ico_star', size: 20, fallback: '⭐')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sliver grid of [WordTile]s that fits phones: 2 columns, 3 on wide screens.
class SliverWordGrid extends ConsumerWidget {
  const SliverWordGrid({super.key, required this.items, required this.onTap});

  final List<VocabItem> items;
  final void Function(VocabItem) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(vocabProvider);
    return SliverLayoutBuilder(
      builder:
          (context, c) => SliverGrid.builder(
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: c.crossAxisExtent > 560 ? 3 : 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .86,
            ),
            itemBuilder:
                (context, i) => WordTile(
                  item: items[i],
                  progress: s.cards[items[i].hy],
                  favorite: s.favorites.contains(items[i].hy),
                  onTap: () => onTap(items[i]),
                ).animate().fadeIn(delay: (20 * (i % 12)).ms, duration: 250.ms).scaleXY(begin: .92, end: 1),
          ),
    );
  }
}

/// Word details: huge picture, spelling, transliteration, translation, memory
/// state, a star and "add to my dictionary".
Future<void> showWordSheet(BuildContext context, VocabItem item, {String? userDeckId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _WordSheet(item: item, userDeckId: userDeckId),
  );
}

class _WordSheet extends ConsumerWidget {
  const _WordSheet({required this.item, this.userDeckId});

  final VocabItem item;
  final String? userDeckId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(vocabProvider);
    final n = ref.read(vocabProvider.notifier);
    final p = s.cards[item.hy];
    final fav = s.favorites.contains(item.hy);
    final now = DateTime.now();
    final topic = ref.watch(vocabLibraryProvider)?.topicOf(item.hy);
    final pal = context.pal;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: pal.outlineStrong, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.gold, width: 3),
              ),
              child: Column(
                children: [
                  WordPicture(
                    item,
                    size: 160,
                  ).animate().scaleXY(begin: .5, end: 1, duration: 350.ms, curve: Curves.easeOutBack),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.hy,
                      style: const TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                        height: 1.1,
                      ),
                    ),
                  ),
                  if (item.tr.isNotEmpty)
                    Text(
                      item.tr,
                      style: const TextStyle(fontSize: 19, fontStyle: FontStyle.italic, color: AppColors.dusk),
                    ),
                  SpeakOnShow(
                    text: item.hy,
                    delay: const Duration(milliseconds: 250),
                    child: Padding(padding: const EdgeInsets.only(top: 8), child: SpeakButton(item.hy)),
                  ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(color: AppColors.tuff)),
                  Text(
                    item.ru,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.pomegranate),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                StrengthMeter(strength: p?.strength ?? Strength.fresh, width: 64, height: 8),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p == null
                        ? tr('Новое слово — ещё не в повторении', 'New word, not in review yet')
                        : tr('${p.strength.label} · повтор ${Srs.dueLabel(p, now)}', '${p.strength.label} · review ${Srs.dueLabel(p, now)}'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: pal.text),
                  ),
                ),
              ],
            ),
            if (p != null && p.lapses > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr('Забывалось: ${p.lapses} ${plural(p.lapses, 'раз', 'раза', 'раз')}', 'Forgotten ${p.lapses} ${enPlural(p.lapses, 'time', 'times')}'),
                    style: TextStyle(color: pal.textMuted),
                  ),
                ),
              ),
            if (topic != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(tr('Тема: ${topic.title}', 'Topic: ${topic.title}'), style: TextStyle(color: pal.textMuted)),
                ),
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => n.toggleFavorite(item.hy),
                  icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: pal.accent),
                  label: Text(fav ? tr('В избранном', 'In favourites') : tr('В избранное', 'Add to favourites')),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _addToDeck(context, ref),
                  icon: const Icon(Icons.playlist_add_rounded),
                  label: Text(tr('В мой словарь', 'To my dictionary')),
                ),
                if (userDeckId != null)
                  FilledButton.tonalIcon(
                    onPressed: () {
                      n.removeFromDeck(userDeckId!, item.hy);
                      Navigator.pop(context);
                    },
                    icon: Icon(Icons.delete_outline_rounded, color: pal.danger),
                    label: Text(tr('Убрать', 'Remove')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToDeck(BuildContext context, WidgetRef ref) async {
    final decks = ref.read(vocabProvider).decks;
    final n = ref.read(vocabProvider.notifier);
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Text(tr('Добавить в словарь', 'Add to dictionary'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                ),
                for (final d in decks)
                  ListTile(
                    leading: Text(d.emoji, style: const TextStyle(fontSize: 28)),
                    title: Text(d.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(tr('${d.items.length} ${plural(d.items.length, 'слово', 'слова', 'слов')}', '${d.items.length} ${enPlural(d.items.length, 'word', 'words')}')),
                    trailing: d.contains(item.hy) ? Icon(Icons.check_rounded, color: context.pal.success) : null,
                    onTap: () => Navigator.pop(context, d.id),
                  ),
                ListTile(
                  leading: Icon(Icons.add_circle_outline_rounded, color: context.pal.accent, size: 30),
                  title: Text(tr('Новый словарь', 'New dictionary'), style: TextStyle(fontWeight: FontWeight.w800)),
                  onTap: () => Navigator.pop(context, ''),
                ),
              ],
            ),
          ),
    );
    if (picked == null) return;
    final id = picked.isEmpty ? n.createDeck(tr('Мой словарь ${decks.length + 1}', 'My dictionary ${decks.length + 1}')) : picked;
    n.addToDeck(id, item);
    if (context.mounted) {
      final title = ref.read(vocabProvider).deck(id)?.title ?? '';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('«${item.hy}» добавлено в «$title»', '“${item.hy}” added to “$title”'))));
    }
  }
}
