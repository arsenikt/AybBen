import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/assets/app_assets.dart';
import '../../core/assets/asset_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/art_icon.dart';
import '../../core/widgets/game_image.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/juice.dart';
import '../../core/widgets/speak_button.dart';
import '../../data/memes.dart';
import '../meta/player_state.dart';
import '../../core/l10n/l10n.dart';

/// "Мемасик-Коллекция": stickers with Armenian idioms, unlocked by playing.
class MemeCollectionScreen extends ConsumerWidget {
  const MemeCollectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(playerProvider.select((p) => p.memes));
    final pal = context.pal;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ScreenBackdrop(asset: AppAssets.bgMemes, dim: .5),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Glass(
                          strong: true,
                          radius: 18,
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        tr('Мемасик-Коллекция', 'Meme Collection'),
                                        maxLines: 1,
                                        style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: pal.text),
                                      ),
                                    ),
                                    Text(
                                      'Memes Collection',
                                      style: TextStyle(color: pal.accent, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${unlocked.length}/${memeCatalog.length}',
                                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: pal.accent),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: .78,
                    ),
                    itemCount: memeCatalog.length,
                    itemBuilder: (context, i) {
                      final m = memeCatalog[i];
                      final open = unlocked.contains(m.id);
                      return _MemeTile(
                        meme: m,
                        unlocked: open,
                      ).animate().fadeIn(delay: (40 * i).ms).scaleXY(begin: .9, end: 1, delay: (40 * i).ms);
                    },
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

Color _rarityColor(MemeRarity r) => switch (r) {
  MemeRarity.common => AppColors.gold,
  MemeRarity.rare => AppColors.sky,
  MemeRarity.legendary => const Color(0xFFFF8FB1),
};

class _MemeTile extends StatelessWidget {
  const _MemeTile({required this.meme, required this.unlocked});

  final MemeCard meme;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:
          unlocked
              ? () => showDialog<void>(context: context, builder: (_) => _MemeDialog(meme: meme))
              : () => ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(tr('Проходи мини-игры: каждая 3-я победа открывает мемасик!', 'Play mini-games: every 3rd win unlocks a meme!')))),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: unlocked ? _rarityColor(meme.rarity) : context.pal.outlineStrong, width: 3),
          boxShadow: [BoxShadow(color: context.pal.shadow, blurRadius: 10, offset: const Offset(0, 5))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GameImage(meme.asset, kind: PlaceholderKind.meme, emoji: meme.emoji),
                  if (!unlocked)
                    ColoredBox(
                      color: const Color(0xDD1E1230),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_rounded, size: 40, color: Colors.white54),
                            const SizedBox(height: 4),
                            Text(
                              meme.rarity.name.toUpperCase(),
                              style: TextStyle(
                                color: _rarityColor(meme.rarity),
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                children: [
                  Text(
                    unlocked ? meme.armenian : '???',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.ink),
                  ),
                  Text(
                    unlocked ? tr('«${meme.literal}»', '“${meme.literal}”') : tr('Закрыто', 'Locked'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.dusk),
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

class _MemeDialog extends StatelessWidget {
  const _MemeDialog({required this.meme});

  final MemeCard meme;

  Future<void> _share(BuildContext context) async {
    // iPad shows the share sheet as a popover and needs to know where from.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
    final files = <XFile>[];
    final path = AssetRegistry.instance.resolve(meme.asset);
    if (path != null) {
      try {
        final data = await rootBundle.load(path);
        final ext = path.substring(path.lastIndexOf('.') + 1);
        files.add(
          XFile.fromData(
            data.buffer.asUint8List(),
            name: 'aybben_${meme.id}.$ext',
            mimeType: ext == 'jpg' || ext == 'jpeg' ? 'image/jpeg' : 'image/$ext',
          ),
        );
      } catch (_) {
        // Share text only.
      }
    }
    await SharePlus.instance.share(
      ShareParams(
        text: meme.shareText,
        sharePositionOrigin: origin,
        files: files.isEmpty ? null : files,
        fileNameOverrides: files.isEmpty ? null : [files.first.name],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _rarityColor(meme.rarity), width: 4),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(aspectRatio: 1, child: GameImage(meme.asset, kind: PlaceholderKind.meme, emoji: meme.emoji)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                children: [
                  Text(
                    meme.armenian,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: AppColors.plum),
                  ),
                  Text(
                    meme.translit,
                    style: const TextStyle(fontSize: 15, color: AppColors.dusk, fontStyle: FontStyle.italic),
                  ),
                  SpeakOnShow(
                    text: meme.armenian,
                    delay: const Duration(milliseconds: 300),
                    child: Padding(padding: const EdgeInsets.only(top: 8), child: SpeakButton(meme.armenian)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr('Дословно: «${meme.literal}»', 'Literally: “${meme.literal}”'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.plum, fontSize: 15),
                  ),
                  Text(
                    tr('Значит: ${meme.meaning}', 'Meaning: ${meme.meaning}'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.pomegranate, fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 18),
                  JuicyButton(
                    label: tr('Поделиться', 'Share'),
                    icon: Icons.share_rounded,
                    gradient: AppGradients.mint,
                    shadow: AppColors.mintDeep,
                    textColor: Colors.white,
                    expand: true,
                    onTap: () => _share(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().scaleXY(begin: .7, end: 1, duration: 300.ms, curve: Curves.easeOutBack);
  }
}
