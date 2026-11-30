/// «Театр языка»: анимированные спектакли о событиях, которые сделали армянский язык таким, какой он есть.
///
/// Спектакль — это сценарий из битов (`assets/data/theater/plays.json`). Каждый бит — сцена из слоёв
/// (фон, спрайты и армянские слова-«актёры») с ключевыми кадрами, подписями, репликой диктора и, если
/// нужно, выбором зрителя. Один сценарий проигрывают приложение (мини-игра `theater`, разбор) и фабрика
/// Reels (`tools/reels/build.py`). Отрисовка — чистая функция от (бит, время), поэтому кадры видео
/// детерминированы.
///
/// Тексты двуязычные: рядом с `"top"` лежит `"top_en"`.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/l10n/l10n.dart';
import '../course/course.dart';

L _l(Map<String, dynamic>? j, String key, [String fallback = '']) {
  final ru = j?[key] as String? ?? fallback;
  return L(ru, j?['${key}_en'] as String? ?? ru);
}

double _d(Object? v, double fallback) => (v as num?)?.toDouble() ?? fallback;

List<Map<String, dynamic>> _maps(Object? v) => (v as List? ?? const []).cast<Map<String, dynamic>>();

/// Состояние слоя в момент времени. Координаты — доли сцены (0..1), s — масштаб, r — градусы.
class LayerPose {
  const LayerPose({this.x = .5, this.y = .5, this.s = 1, this.r = 0, this.o = 1});

  factory LayerPose.fromJson(Map<String, dynamic>? j, [LayerPose base = const LayerPose()]) =>
      j == null
          ? base
          : LayerPose(
            x: _d(j['x'], base.x),
            y: _d(j['y'], base.y),
            s: _d(j['s'], base.s),
            r: _d(j['r'], base.r),
            o: _d(j['o'], base.o),
          );

  final double x, y, s, r, o;

  LayerPose lerp(LayerPose b, double t) => LayerPose(
    x: x + (b.x - x) * t,
    y: y + (b.y - y) * t,
    s: s + (b.s - s) * t,
    r: r + (b.r - r) * t,
    o: o + (b.o - o) * t,
  );
}

/// Ключевой кадр: к моменту [t] (секунды от начала бита) слой приходит в [pose].
class Keyframe {
  const Keyframe(this.t, this.pose, this.ease);

  final double t;
  final LayerPose pose;
  final String ease;
}

/// Армянское слово спектакля. Оно играет на сцене, попадает в проверку и в «Словарь».
class PlayWord {
  PlayWord.fromJson(Map<String, dynamic> j)
    : hy = j['hy'] as String,
      tr = j['tr'] as String? ?? '',
      meaning = L(j['ru'] as String, j['en'] as String),
      emoji = j['e'] as String?;

  final String hy;
  final String tr;
  final L meaning;
  final String? emoji;

  VocabItem get vocab => VocabItem(hy: hy, tr: tr, ru: meaning.text, emoji: emoji, alt: L10n.isEn ? meaning.ru : meaning.en);
}

/// Один «живой» слой сцены: спрайт, эмодзи или слово.
class StageLayer {
  StageLayer.fromJson(Map<String, dynamic> j, List<PlayWord> words)
    : img = j['img'] as String?,
      emoji = j['emoji'] as String?,
      word = j['word'] == null ? null : words[(j['word'] as num).toInt()],
      sayAt = _d(j['sayAt'], .5),
      meaningAt = _d(j['meaningAt'], 1.4),
      w = _d(j['w'], j['word'] == null ? .4 : .8),
      flip = j['flip'] as bool? ?? false,
      loop = j['loop'] as String?,
      start = LayerPose.fromJson(j['at'] as Map<String, dynamic>?) {
    var prev = start;
    keyframes = [
      for (final k in _maps(j['kf'])) Keyframe(_d(k['t'], 0), prev = LayerPose.fromJson(k, prev), k['ease'] as String? ?? 'inOut'),
    ];
  }

  /// Ключ ассета без расширения, например `theater/th_scroll`.
  final String? img;
  final String? emoji;

  /// Слово-актёр: карточка, на которой буквы проступают по одной.
  final PlayWord? word;

  /// Секунда бита, когда слово звучит и начинает проступать.
  final double sayAt;

  /// Через сколько секунд после [sayAt] открывается перевод.
  final double meaningAt;

  /// Ширина в долях ширины сцены.
  final double w;
  final bool flip;

  /// Фоновое «дыхание»: bob, float, pulse, sway, spin.
  final String? loop;
  final LayerPose start;
  late final List<Keyframe> keyframes;

  LayerPose poseAt(double t) {
    var from = start;
    var t0 = 0.0;
    for (final k in keyframes) {
      if (t <= k.t) {
        final span = k.t - t0;
        final f = span <= 0 ? 1.0 : ((t - t0) / span).clamp(0.0, 1.0);
        return from.lerp(k.pose, ease(k.ease, f));
      }
      from = k.pose;
      t0 = k.t;
    }
    return from;
  }
}

/// Вариант выбора зрителя.
class PlayChoice {
  PlayChoice.fromJson(Map<String, dynamic> j) : label = _l(j, 'label'), react = _l(j, 'react'), ok = j['ok'] as bool? ?? false;

  final L label;

  /// Реакция сцены на выбор.
  final L react;

  /// Историческая версия, с которой согласны учёные.
  final bool ok;
}

/// Один бит сценария.
class PlayBeat {
  PlayBeat.fromJson(Map<String, dynamic> j, List<PlayWord> words)
    : dur = _d(j['dur'], 5),
      bg = j['bg'] as String?,
      bgTo = j['bgTo'] as String?,
      bgAt = _d(j['bgAt'], 1),
      bgFade = _d(j['bgFade'], 1.2),
      cam = LayerPose.fromJson(j['cam'] as Map<String, dynamic>?),
      camTo = LayerPose.fromJson(j['camTo'] as Map<String, dynamic>?, LayerPose.fromJson(j['cam'] as Map<String, dynamic>?)),
      top = _l(j, 'top'),
      bottom = _l(j, 'bottom'),
      vo = _l(j, 'vo'),
      note = _l(j, 'note'),
      question = _l(j, 'question'),
      big = j['big'] as bool? ?? false,
      appOnly = j['appOnly'] as bool? ?? false,
      fx = j['fx'] as String?,
      choices = [for (final c in _maps(j['choices'])) PlayChoice.fromJson(c)],
      layers = [for (final l in _maps(j['layers'])) StageLayer.fromJson(l, words)];

  /// Длительность в приложении; в Reels растягивается, если реплика диктора длиннее.
  final double dur;
  final String? bg;

  /// Второй фон, проступающий поверх [bg] с секунды [bgAt] за [bgFade] секунд.
  final String? bgTo;
  final double bgAt;
  final double bgFade;

  /// Камера: масштаб и смещение фона от [cam] к [camTo] за длительность бита.
  final LayerPose cam;
  final LayerPose camTo;

  /// Подписи. `**слово**` подсвечивается золотом.
  final L top;
  final L bottom;

  /// Реплика диктора для Reels.
  final L vo;

  /// Пояснение для режима «Разбор».
  final L note;
  final L question;
  final bool big;

  /// Бит виден только в приложении: в Reels не попадает.
  final bool appOnly;

  /// Частицы: sparkles, dust, embers, stars.
  final String? fx;
  final List<PlayChoice> choices;
  final List<StageLayer> layers;

  bool get isChoice => choices.isNotEmpty;
}

/// Вопрос проверки после спектакля.
class PlayCheck {
  PlayCheck.fromJson(Map<String, dynamic> j)
    : q = _l(j, 'q'),
      opts = (j['opts'] as List).cast<String>(),
      _optsEn = (j['opts_en'] as List?)?.cast<String>(),
      a = (j['a'] as num).toInt();

  final L q;
  final List<String> opts;
  final List<String>? _optsEn;

  /// Номер верного варианта.
  final int a;

  List<String> get options => L10n.isEn ? _optsEn ?? opts : opts;
}

/// Один из крючков первых секунд ролика (для сравнения по статистике).
class ReelHook {
  ReelHook.fromJson(Map<String, dynamic> j) : id = j['id'] as String, top = _l(j, 'top'), bottom = _l(j, 'bottom'), vo = _l(j, 'vo');

  final String id;
  final L top;
  final L bottom;
  final L vo;
}

class ReelMeta {
  ReelMeta.fromJson(Map<String, dynamic>? j)
    : hooks = [for (final h in _maps(j?['hooks'])) ReelHook.fromJson(h)],
      ask = _l(j, 'ask'),
      cta = _l(j, 'cta'),
      ctaVo = _l(j, 'ctaVo'),
      caption = _l(j, 'caption'),
      comment = _l(j, 'comment'),
      _tags = (j?['tags'] as List? ?? const []).cast<String>(),
      _tagsEn = (j?['tags_en'] as List? ?? const []).cast<String>();

  final List<ReelHook> hooks;
  final L ask;
  final L cta;
  final L ctaVo;
  final L caption;

  /// Закреплённый комментарий.
  final L comment;
  final List<String> _tags;
  final List<String> _tagsEn;

  List<String> get tags => L10n.isEn ? _tagsEn : _tags;
}

class Play {
  Play._(Map<String, dynamic> j, this.words)
    : id = j['id'] as String,
      number = (j['n'] as num).toInt(),
      title = _l(j, 'title'),
      era = _l(j, 'era'),
      tagline = _l(j, 'tagline'),
      summary = _l(j, 'summary'),
      emoji = j['emoji'] as String? ?? '🎭',
      poster = j['poster'] as String?,
      beats = [for (final b in _maps(j['beats'])) PlayBeat.fromJson(b, words)],
      checks = [for (final c in _maps(j['checks'])) PlayCheck.fromJson(c)],
      reel = ReelMeta.fromJson(j['reel'] as Map<String, dynamic>?);

  factory Play.fromJson(Map<String, dynamic> j) => Play._(j, [for (final w in _maps(j['words'])) PlayWord.fromJson(w)]);

  final String id;

  /// Место на «реке языка».
  final int number;
  final L title;
  final L era;
  final L tagline;
  final L summary;
  final String emoji;
  final String? poster;
  final List<PlayWord> words;
  final List<PlayBeat> beats;
  final List<PlayCheck> checks;
  final ReelMeta reel;

  double get duration => beats.fold(0, (a, b) => a + b.dur);

  /// Все картинки сценария — чтобы декодировать их заранее.
  Set<String> get images => {
    for (final b in beats) ...[
      if (b.bg != null) b.bg!,
      if (b.bgTo != null) b.bgTo!,
      for (final l in b.layers)
        if (l.img != null) l.img!,
    ],
  };
}

/// Объявленный, но ещё не поставленный спектакль: виден на «реке языка».
class PlayStub {
  PlayStub.fromJson(Map<String, dynamic> j)
    : number = (j['n'] as num).toInt(),
      title = _l(j, 'title'),
      era = _l(j, 'era'),
      emoji = j['emoji'] as String? ?? '🎭';

  final int number;
  final L title;
  final L era;
  final String emoji;
}

/// Все спектакли. Загружаются при старте приложения.
class TheaterData {
  TheaterData(this.plays, [this.upcoming = const []]);

  factory TheaterData.fromJson(Map<String, dynamic> j) => TheaterData(
    [for (final p in _maps(j['plays'])) Play.fromJson(p)]..sort((a, b) => a.number.compareTo(b.number)),
    [for (final p in _maps(j['upcoming'])) PlayStub.fromJson(p)],
  );

  static const path = 'assets/data/theater/plays.json';
  static TheaterData? instance;

  static Future<void> load() async {
    instance = TheaterData.fromJson(jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>);
  }

  final List<Play> plays;
  final List<PlayStub> upcoming;

  Play? byId(String id) {
    for (final p in plays) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Слова всех спектаклей — часть словаря игрока.
  List<VocabItem> get vocab => [
    for (final p in plays)
      for (final w in p.words) w.vocab,
  ];
}

double ease(String name, double t) => switch (name) {
  'linear' => t,
  'in' => t * t,
  'out' => 1 - (1 - t) * (1 - t),
  'back' => 1 + 2.70158 * (t - 1) * (t - 1) * (t - 1) + 1.70158 * (t - 1) * (t - 1),
  'step' => t < 1 ? 0 : 1,
  _ => t < .5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t),
};
