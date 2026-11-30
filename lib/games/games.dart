import '../engine/mini_game_registry.dart';
import 'learn_cards/learn_cards_game.dart';
import 'pair_match/pair_match_game.dart';
import 'sentence_builder/sentence_builder_game.dart';
import 'theater/theater_game.dart';
import 'tinder_alphabet/tinder_alphabet_game.dart';
import 'word_battle/word_battle_game.dart';
import 'yerevan_reaction/yerevan_reaction_game.dart';

/// Register every mini-game mechanic here. A new mechanic needs:
///   1. a `MiniGameLevel` subclass with `fromJson`,
///   2. a widget that drives a `MiniGameController`,
///   3. a `MiniGameDefinition` registered below,
///   4. levels with the new `type` — handcrafted in assets/data/levels.json or
///      generated from the course by `lib/course/lesson_generator.dart`.
void registerBuiltInGames() {
  MiniGameRegistry.register(tinderAlphabetDefinition);
  MiniGameRegistry.register(wordBattleDefinition);
  MiniGameRegistry.register(yerevanReactionDefinition);
  MiniGameRegistry.register(learnCardsDefinition);
  MiniGameRegistry.register(pairMatchDefinition);
  MiniGameRegistry.register(sentenceBuilderDefinition);
  MiniGameRegistry.register(theaterDefinition);
}
