import 'dart:convert';

import 'mini_game_level.dart';
import 'mini_game_registry.dart';

/// Handcrafted levels ("сценки"); the course plays them by id.
const kLevelsAsset = 'assets/data/levels.json';

/// Parses the level list; each entry is dispatched by its `type` field.
List<MiniGameLevel> parseLevels(String rawJson) {
  final data = jsonDecode(rawJson) as Map<String, dynamic>;
  return (data['levels'] as List).cast<Map<String, dynamic>>().map(MiniGameRegistry.parseLevel).toList(growable: false);
}
