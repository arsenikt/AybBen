/// Base data model shared by every mini-game level.
///
/// Concrete games extend this and parse their own extra fields from the same
/// JSON object (see assets/data/levels.json). The `type` field of the JSON
/// selects which [MiniGameDefinition] parses and builds the level.
abstract class MiniGameLevel {
  MiniGameLevel.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      topic = json['topic'] as String? ?? '',
      title = json['title'] as String? ?? '',
      subtitle = json['subtitle'] as String? ?? '',
      howTo = json['howTo'] as String? ?? '',
      background = _key('backgrounds', json['background'] as String?),
      palette = json['palette'] as String?,
      host = _key('characters', json['host'] as String?),
      hostName = json['hostName'] as String?,
      hostEmoji = json['hostEmoji'] as String?,
      timeLimit = (json['timeLimit'] as num?)?.toDouble() ?? 15,
      reward = (json['reward'] as num?)?.toInt() ?? 30,
      untimed = json['untimed'] as bool? ?? false,
      funFact = json['funFact'] as String?;

  /// Registry key, e.g. `tinder_alphabet`.
  String get type;

  final String id;

  /// Feed category chip, e.g. "История: Оборона".
  final String topic;

  /// Russian title and English subtitle, like on the store mockups.
  final String title;
  final String subtitle;

  /// One-line rules shown on the intro card.
  final String howTo;

  /// Full asset keys (no extension) — may point to files that don't exist yet.
  final String? background;
  final String? palette;
  final String? host;
  final String? hostName;
  final String? hostEmoji;

  /// Session length in seconds (5–15 s is the sweet spot).
  final double timeLimit;
  final int reward;

  /// Learning levels (e.g. flashcards) never run a countdown.
  final bool untimed;
  final String? funFact;

  static String? _key(String folder, String? name) {
    if (name == null || name.isEmpty) return null;
    return name.startsWith('assets/') ? name : 'assets/$folder/$name';
  }
}
