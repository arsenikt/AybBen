import 'package:flutter/widgets.dart';
import '../core/l10n/l10n.dart' as l10n;

import 'mini_game_controller.dart';
import 'mini_game_level.dart';

/// Everything the engine needs to know about one kind of mini-game.
///
/// Adding a new mechanic = one level model + one widget + one definition
/// registered in `registerBuiltInGames()`. The feed and host don't change.
class MiniGameDefinition<L extends MiniGameLevel> {
  const MiniGameDefinition({
    required this.type,
    required this.name,
    required this.parse,
    required Widget Function(L level, MiniGameController controller) builder,
  }) : _builder = builder;

  /// Value of the `type` field in levels JSON.
  final String type;
  final l10n.L name;
  String get displayName => name.text;
  final L Function(Map<String, dynamic> json) parse;
  final Widget Function(L level, MiniGameController controller) _builder;

  Widget build(MiniGameLevel level, MiniGameController controller) => _builder(level as L, controller);
}

/// Factory for levels and game widgets, keyed by JSON `type`.
abstract final class MiniGameRegistry {
  static final Map<String, MiniGameDefinition> _defs = {};

  static void register(MiniGameDefinition def) => _defs[def.type] = def;

  static Iterable<MiniGameDefinition> get all => _defs.values;

  static MiniGameLevel parseLevel(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    final def = _defs[type];
    if (def == null) {
      throw ArgumentError('Unknown mini-game type "$type" in level ${json['id']}');
    }
    return def.parse(json);
  }

  static Widget build(MiniGameLevel level, MiniGameController controller) {
    final def = _defs[level.type];
    if (def == null) throw StateError('No definition registered for ${level.type}');
    return def.build(level, controller);
  }
}
