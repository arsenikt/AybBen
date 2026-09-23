import '../core/assets/app_assets.dart';

/// A collectible sticker: an Armenian idiom with its literal and real meaning.
class MemeCard {
  const MemeCard({
    required this.id,
    required this.armenian,
    required this.translit,
    required this.literal,
    required this.meaning,
    required this.emoji,
    this.rarity = MemeRarity.common,
  });

  final String id;
  final String armenian;
  final String translit;

  /// Word-for-word translation, the funny part.
  final String literal;

  /// What people actually mean.
  final String meaning;
  final String emoji;
  final MemeRarity rarity;

  String get asset => AppAssets.meme(id);

  String get shareText =>
      '$armenian ($translit)\n'
      'Дословно: «$literal»\n'
      'На самом деле: $meaning\n\n'
      '#AybBen — учи армянский в мини-играх';
}

enum MemeRarity { common, rare, legendary }

const memeCatalog = <MemeCard>[
  MemeCard(
    id: 'hogid_utem',
    armenian: 'Հոգիդ ուտեմ',
    translit: 'Hogid utem',
    literal: 'Съем твою душу',
    meaning: 'нежное «обожаю тебя, дорогой»',
    emoji: '😋',
  ),
  MemeCard(
    id: 'tsavd_tanem',
    armenian: 'Ցավդ տանեմ',
    translit: 'Tsavd tanem',
    literal: 'Заберу твою боль',
    meaning: '«дорогой мой» — универсальная ласка',
    emoji: '🤗',
  ),
  MemeCard(
    id: 'jigyard_utem',
    armenian: 'Ջիգյարդ ուտեմ',
    translit: 'Jigyard utem',
    literal: 'Съем твою печень',
    meaning: 'высшая степень любви',
    emoji: '😍',
    rarity: MemeRarity.rare,
  ),
  MemeCard(
    id: 'inch_ka_chka',
    armenian: 'Ի՞նչ կա, չկա',
    translit: 'Inch ka, chka',
    literal: 'Что есть, чего нет?',
    meaning: '«Как дела, что нового?»',
    emoji: '🤔',
  ),
  MemeCard(
    id: 'kefd_vonts_a',
    armenian: 'Քեֆդ ո՞նց ա',
    translit: 'Kefd vonts a',
    literal: 'Как твой кайф?',
    meaning: '«Как настроение?»',
    emoji: '😎',
  ),
  MemeCard(
    id: 'akhpers',
    armenian: 'Ախպերս',
    translit: 'Akhpers',
    literal: 'Брат мой',
    meaning: 'обращение к любому хорошему человеку',
    emoji: '🤝',
  ),
  MemeCard(
    id: 'vay_merra',
    armenian: 'Վա՜յ, մեռա',
    translit: 'Vay, merra',
    literal: 'Ой, я умер',
    meaning: 'от смеха, шока или восторга',
    emoji: '😵',
    rarity: MemeRarity.rare,
  ),
  MemeCard(
    id: 'achkd_luys',
    armenian: 'Աչքդ լույս',
    translit: 'Achkd luys',
    literal: 'Свет твоим глазам',
    meaning: '«Поздравляю с радостной новостью!»',
    emoji: '✨',
  ),
  MemeCard(
    id: 'shat_apres',
    armenian: 'Շատ ապրես',
    translit: 'Shat apres',
    literal: 'Живи долго',
    meaning: '«Спасибо! Молодец!»',
    emoji: '🙏',
  ),
  MemeCard(
    id: 'glukhs_mi_tar',
    armenian: 'Գլուխս մի տար',
    translit: 'Glukhs mi tar',
    literal: 'Не уноси мою голову',
    meaning: '«Не морочь мне голову»',
    emoji: '🤯',
    rarity: MemeRarity.rare,
  ),
  MemeCard(
    id: 'anush_lini',
    armenian: 'Անուշ լինի',
    translit: 'Anush lini',
    literal: 'Пусть будет сладко',
    meaning: '«Приятного аппетита!» / «На здоровье!»',
    emoji: '🍯',
  ),
  MemeCard(
    id: 'sirts_kotretsir',
    armenian: 'Սիրտս կոտրեցիր',
    translit: 'Sirts kotretsir',
    literal: 'Ты разбил мне сердце',
    meaning: 'драматично — когда не доел долму',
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
