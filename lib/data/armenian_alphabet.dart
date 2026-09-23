/// The 38 letters of Mashtots' alphabet (+ the ligature և), ordered.
class ArmLetter {
  const ArmLetter(this.upper, this.lower, this.name, this.sound, this.translit);

  final String upper;
  final String lower;

  /// Letter name in Russian transcription ("Айб").
  final String name;

  /// Approximate sound in Russian notation ("[а]").
  final String sound;

  /// Latin transliteration ("a").
  final String translit;

  String get pair => '$upper $lower';
}

const armenianAlphabet = <ArmLetter>[
  ArmLetter('Ա', 'ա', 'Айб', '[а]', 'a'),
  ArmLetter('Բ', 'բ', 'Бен', '[б]', 'b'),
  ArmLetter('Գ', 'գ', 'Гим', '[г]', 'g'),
  ArmLetter('Դ', 'դ', 'Да', '[д]', 'd'),
  ArmLetter('Ե', 'ե', 'Еч', '[е]', 'e'),
  ArmLetter('Զ', 'զ', 'За', '[з]', 'z'),
  ArmLetter('Է', 'է', 'Э', '[э]', 'ē'),
  ArmLetter('Ը', 'ը', 'Ыт', '[ы]', 'ə'),
  ArmLetter('Թ', 'թ', 'Тхо', '[тʰ]', 'tʼ'),
  ArmLetter('Ժ', 'ժ', 'Же', '[ж]', 'zh'),
  ArmLetter('Ի', 'ի', 'Ини', '[и]', 'i'),
  ArmLetter('Լ', 'լ', 'Люн', '[л]', 'l'),
  ArmLetter('Խ', 'խ', 'Хе', '[х]', 'kh'),
  ArmLetter('Ծ', 'ծ', 'Ца', '[ц]', 'ts'),
  ArmLetter('Կ', 'կ', 'Кен', '[к]', 'k'),
  ArmLetter('Հ', 'հ', 'Хо', '[h]', 'h'),
  ArmLetter('Ձ', 'ձ', 'Дза', '[дз]', 'dz'),
  ArmLetter('Ղ', 'ղ', 'Гхат', '[гх]', 'gh'),
  ArmLetter('Ճ', 'ճ', 'Че', '[ч]', 'ch'),
  ArmLetter('Մ', 'մ', 'Мен', '[м]', 'm'),
  ArmLetter('Յ', 'յ', 'Йи', '[й]', 'y'),
  ArmLetter('Ն', 'ն', 'Ну', '[н]', 'n'),
  ArmLetter('Շ', 'շ', 'Ша', '[ш]', 'sh'),
  ArmLetter('Ո', 'ո', 'Во', '[во]', 'vo'),
  ArmLetter('Չ', 'չ', 'Чха', '[чʰ]', 'chʼ'),
  ArmLetter('Պ', 'պ', 'Пе', '[п]', 'p'),
  ArmLetter('Ջ', 'ջ', 'Дже', '[дж]', 'j'),
  ArmLetter('Ռ', 'ռ', 'Ра', '[рр]', 'rr'),
  ArmLetter('Ս', 'ս', 'Се', '[с]', 's'),
  ArmLetter('Վ', 'վ', 'Вев', '[в]', 'v'),
  ArmLetter('Տ', 'տ', 'Тюн', '[т]', 't'),
  ArmLetter('Ր', 'ր', 'Ре', '[р]', 'r'),
  ArmLetter('Ց', 'ց', 'Цхо', '[цʰ]', 'tsʼ'),
  ArmLetter('Ւ', 'ւ', 'Юн', '[в/у]', 'w'),
  ArmLetter('Փ', 'փ', 'Пюр', '[пʰ]', 'pʼ'),
  ArmLetter('Ք', 'ք', 'Кхе', '[кʰ]', 'kʼ'),
  ArmLetter('Օ', 'օ', 'О', '[о]', 'o'),
  ArmLetter('Ֆ', 'ֆ', 'Фе', '[ф]', 'f'),
];

ArmLetter? letterByUpper(String upper) {
  for (final l in armenianAlphabet) {
    if (l.upper == upper) return l;
  }
  return null;
}

/// Splits an Armenian word into letter tiles, keeping the digraph "ու" as one
/// tile (it reads as a single sound [у]). Returns upper-case tiles.
List<String> splitArmenianWord(String word) {
  final chars = word.toUpperCase().runes.map(String.fromCharCode).toList();
  final tiles = <String>[];
  for (var i = 0; i < chars.length; i++) {
    if (chars[i] == 'Ո' && i + 1 < chars.length && chars[i + 1] == 'Ւ') {
      tiles.add('ՈՒ');
      i++;
    } else if (chars[i].trim().isNotEmpty) {
      tiles.add(chars[i]);
    }
  }
  return tiles;
}
