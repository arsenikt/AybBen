import '../core/assets/app_assets.dart';
import '../core/l10n/l10n.dart';

/// A collectible sticker: an Armenian idiom with its literal and real meaning.
class MemeCard {
  const MemeCard({
    required this.id,
    required this.armenian,
    required this.translit,
    required String literal,
    required String meaning,
    required String literalEn,
    required String meaningEn,
    required this.emoji,
    this.rarity = MemeRarity.common,
  }) : _literal = literal,
       _meaning = meaning,
       _literalEn = literalEn,
       _meaningEn = meaningEn;

  final String id;
  final String armenian;
  final String translit;

  /// Word-for-word translation, the funny part.
  String get literal => tr(_literal, _literalEn);

  /// What people actually mean.
  String get meaning => tr(_meaning, _meaningEn);
  final String emoji;
  final String _literal, _meaning, _literalEn, _meaningEn;
  final MemeRarity rarity;

  String get asset => AppAssets.meme(id);

  String get shareText =>
      '$armenian ($translit)\n'
      '${tr('Дословно: «$literal»', 'Literally: “$literal”')}\n'
      '${tr('На самом деле: $meaning', 'It really means: $meaning')}\n\n'
      '${tr('#AybBen — учи армянский в мини-играх', '#AybBen: learn Armenian through mini-games')}';
}

enum MemeRarity { common, rare, legendary }

const memeCatalog = <MemeCard>[
  MemeCard(
    id: 'hogid_utem',
    armenian: 'Հոգիդ ուտեմ',
    translit: 'Hogid utem',
    literal: 'Съем твою душу',
    meaning: 'нежное «обожаю тебя, дорогой»',
    literalEn: 'I eat your soul',
    meaningEn: 'a tender “I adore you, dear”',
    emoji: '😋',
  ),
  MemeCard(
    id: 'tsavd_tanem',
    armenian: 'Ցավդ տանեմ',
    translit: 'Tsavd tanem',
    literal: 'Заберу твою боль',
    meaning: '«дорогой мой» — универсальная ласка',
    literalEn: 'I’ll take your pain',
    meaningEn: '“my dear”, the all-purpose endearment',
    emoji: '🤗',
  ),
  MemeCard(
    id: 'jigyard_utem',
    armenian: 'Ջիգյարդ ուտեմ',
    translit: 'Jigyard utem',
    literal: 'Съем твою печень',
    meaning: 'высшая степень любви',
    literalEn: 'I eat your liver',
    meaningEn: 'the highest degree of love',
    emoji: '😍',
    rarity: MemeRarity.rare,
  ),
  MemeCard(
    id: 'inch_ka_chka',
    armenian: 'Ի՞նչ կա, չկա',
    translit: 'Inch ka, chka',
    literal: 'Что есть, чего нет?',
    meaning: '«Как дела, что нового?»',
    literalEn: 'What is there, what isn’t?',
    meaningEn: '“How are things, what’s new?”',
    emoji: '🤔',
  ),
  MemeCard(
    id: 'kefd_vonts_a',
    armenian: 'Քեֆդ ո՞նց ա',
    translit: 'Kefd vonts a',
    literal: 'Как твой кайф?',
    meaning: '«Как настроение?»',
    literalEn: 'How is your kef?',
    meaningEn: '“How’s your mood?”',
    emoji: '😎',
  ),
  MemeCard(
    id: 'akhpers',
    armenian: 'Ախպերս',
    translit: 'Akhpers',
    literal: 'Брат мой',
    meaning: 'обращение к любому хорошему человеку',
    literalEn: 'My brother',
    meaningEn: 'what you call any good person',
    emoji: '🤝',
  ),
  MemeCard(
    id: 'vay_merra',
    armenian: 'Վա՜յ, մեռա',
    translit: 'Vay, merra',
    literal: 'Ой, я умер',
    meaning: 'от смеха, шока или восторга',
    literalEn: 'Oh, I died',
    meaningEn: 'from laughter, shock or delight',
    emoji: '😵',
    rarity: MemeRarity.rare,
  ),
  MemeCard(
    id: 'achkd_luys',
    armenian: 'Աչքդ լույս',
    translit: 'Achkd luys',
    literal: 'Свет твоим глазам',
    meaning: '«Поздравляю с радостной новостью!»',
    literalEn: 'Light to your eyes',
    meaningEn: '“Congratulations on the happy news!”',
    emoji: '✨',
  ),
  MemeCard(
    id: 'shat_apres',
    armenian: 'Շատ ապրես',
    translit: 'Shat apres',
    literal: 'Живи долго',
    meaning: '«Спасибо! Молодец!»',
    literalEn: 'Live long',
    meaningEn: '“Thank you! Well done!”',
    emoji: '🙏',
  ),
  MemeCard(
    id: 'glukhs_mi_tar',
    armenian: 'Գլուխս մի տար',
    translit: 'Glukhs mi tar',
    literal: 'Не уноси мою голову',
    meaning: '«Не морочь мне голову»',
    literalEn: 'Don’t carry off my head',
    meaningEn: '“Stop bugging me”',
    emoji: '🤯',
    rarity: MemeRarity.rare,
  ),
  MemeCard(
    id: 'anush_lini',
    armenian: 'Անուշ լինի',
    translit: 'Anush lini',
    literal: 'Пусть будет сладко',
    meaning: '«Приятного аппетита!» / «На здоровье!»',
    literalEn: 'May it be sweet',
    meaningEn: '“Enjoy your meal!” / “You’re welcome!”',
    emoji: '🍯',
  ),
  MemeCard(
    id: 'sirts_kotretsir',
    armenian: 'Սիրտս կոտրեցիր',
    translit: 'Sirts kotretsir',
    literal: 'Ты разбил мне сердце',
    meaning: 'драматично — когда не доел долму',
    literalEn: 'You broke my heart',
    meaningEn: 'said dramatically, when you leave dolma on your plate',
    emoji: '💔',
    rarity: MemeRarity.legendary,
  ),
];

MemeCard? memeById(String id) {
  for (final m in memeCatalog) {
    if (m.id == id) return m;
  }
  return null;
}
