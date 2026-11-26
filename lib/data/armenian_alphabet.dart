import '../core/l10n/l10n.dart';

/// The 38 letters of Mashtots' alphabet (+ the ligature և), ordered.
class ArmLetter {
  const ArmLetter(this.upper, this.lower, this._name, this._sound, this.translit, this._nameEn, this._soundEn);

  final String upper;
  final String lower;

  final String _name, _nameEn, _sound, _soundEn;

  /// Letter name in the learner's script ("Айб" / "Ayb").
  String get name => tr(_name, _nameEn);

  /// Approximate sound in the learner's notation ("[а]" / "[a]").
  String get sound => tr(_sound, _soundEn);

  /// Latin transliteration ("a").
  final String translit;

  String get pair => '$upper $lower';
}

const armenianAlphabet = <ArmLetter>[
  ArmLetter('Ա', 'ա', 'Айб', '[а]', 'a', 'Ayb', '[a]'),
  ArmLetter('Բ', 'բ', 'Бен', '[б]', 'b', 'Ben', '[b]'),
  ArmLetter('Գ', 'գ', 'Гим', '[г]', 'g', 'Gim', '[g]'),
  ArmLetter('Դ', 'դ', 'Да', '[д]', 'd', 'Da', '[d]'),
  ArmLetter('Ե', 'ե', 'Еч', '[е]', 'e', 'Yech', '[ye/e]'),
  ArmLetter('Զ', 'զ', 'За', '[з]', 'z', 'Za', '[z]'),
  ArmLetter('Է', 'է', 'Э', '[э]', 'ē', 'Eh', '[eh]'),
  ArmLetter('Ը', 'ը', 'Ыт', '[ы]', 'ə', 'Ut', '[uh]'),
  ArmLetter('Թ', 'թ', 'Тхо', '[тʰ]', 'tʼ', 'To', '[tʰ]'),
  ArmLetter('Ժ', 'ժ', 'Же', '[ж]', 'zh', 'Zhe', '[zh]'),
  ArmLetter('Ի', 'ի', 'Ини', '[и]', 'i', 'Ini', '[ee]'),
  ArmLetter('Լ', 'լ', 'Люн', '[л]', 'l', 'Lyun', '[l]'),
  ArmLetter('Խ', 'խ', 'Хе', '[х]', 'kh', 'Kheh', '[kh]'),
  ArmLetter('Ծ', 'ծ', 'Ца', '[ц]', 'ts', 'Tsa', '[ts]'),
  ArmLetter('Կ', 'կ', 'Кен', '[к]', 'k', 'Ken', '[k]'),
  ArmLetter('Հ', 'հ', 'Хо', '[h]', 'h', 'Ho', '[h]'),
  ArmLetter('Ձ', 'ձ', 'Дза', '[дз]', 'dz', 'Dza', '[dz]'),
  ArmLetter('Ղ', 'ղ', 'Гхат', '[гх]', 'gh', 'Ghat', '[gh]'),
  ArmLetter('Ճ', 'ճ', 'Че', '[ч]', 'ch', 'Cheh', '[ch]'),
  ArmLetter('Մ', 'մ', 'Мен', '[м]', 'm', 'Men', '[m]'),
  ArmLetter('Յ', 'յ', 'Йи', '[й]', 'y', 'Yi', '[y]'),
  ArmLetter('Ն', 'ն', 'Ну', '[н]', 'n', 'Nu', '[n]'),
  ArmLetter('Շ', 'շ', 'Ша', '[ш]', 'sh', 'Sha', '[sh]'),
  ArmLetter('Ո', 'ո', 'Во', '[во]', 'vo', 'Vo', '[vo]'),
  ArmLetter('Չ', 'չ', 'Чха', '[чʰ]', 'chʼ', 'Cha', '[chʰ]'),
  ArmLetter('Պ', 'պ', 'Пе', '[п]', 'p', 'Peh', '[p]'),
  ArmLetter('Ջ', 'ջ', 'Дже', '[дж]', 'j', 'Jheh', '[j]'),
  ArmLetter('Ռ', 'ռ', 'Ра', '[рр]', 'rr', 'Ra', '[rr]'),
  ArmLetter('Ս', 'ս', 'Се', '[с]', 's', 'Seh', '[s]'),
  ArmLetter('Վ', 'վ', 'Вев', '[в]', 'v', 'Vev', '[v]'),
  ArmLetter('Տ', 'տ', 'Тюн', '[т]', 't', 'Tyun', '[t]'),
  ArmLetter('Ր', 'ր', 'Ре', '[р]', 'r', 'Reh', '[r]'),
  ArmLetter('Ց', 'ց', 'Цхо', '[цʰ]', 'tsʼ', 'Tso', '[tsʰ]'),
  ArmLetter('Ւ', 'ւ', 'Юн', '[в/у]', 'w', 'Yiwn', '[v/u]'),
  ArmLetter('Փ', 'փ', 'Пюр', '[пʰ]', 'pʼ', 'Pyur', '[pʰ]'),
  ArmLetter('Ք', 'ք', 'Кхе', '[кʰ]', 'kʼ', 'Keh', '[kʰ]'),
  ArmLetter('Օ', 'օ', 'О', '[о]', 'o', 'Oh', '[o]'),
  ArmLetter('Ֆ', 'ֆ', 'Фе', '[ф]', 'f', 'Feh', '[f]'),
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
