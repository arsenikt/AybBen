/// Two interface languages: the learner reads either Russian or English, the
/// course itself always teaches Armenian.
///
/// Strings are written in place as `tr('Привет', 'Hello')`. The current
/// language is a plain global so that enums, the lesson generator and other
/// code without a BuildContext can use it; the app rebuilds from the top when
/// it changes (see `AybBenApp`).
library;

import 'dart:ui' show Locale;

/// The language translations and the interface are shown in.
enum LearnerLang { ru, en }

/// The player's choice in the settings; [system] follows the device language.
enum LanguagePref {
  system,
  ru,
  en;

  LearnerLang resolve(List<Locale> device) => switch (this) {
    LanguagePref.ru => LearnerLang.ru,
    LanguagePref.en => LearnerLang.en,
    LanguagePref.system => detectLang(device),
  };
}

/// Device languages whose speakers are best served by the Russian course.
const _russianReaders = {'ru', 'be', 'kk', 'ky', 'tg'};

/// The first device language decides: Russian for Russian readers, English for
/// everyone else.
LearnerLang detectLang(List<Locale> device) =>
    device.isNotEmpty && _russianReaders.contains(device.first.languageCode) ? LearnerLang.ru : LearnerLang.en;

abstract final class L10n {
  static LearnerLang lang = LearnerLang.ru;

  static bool get isEn => lang == LearnerLang.en;
}

/// Picks the string for the current language.
String tr(String ru, String en) => L10n.isEn ? en : ru;

/// A bilingual label for const contexts (enum constructors, const lists).
class L {
  const L(this.ru, this.en);

  final String ru;
  final String en;

  String get text => tr(ru, en);
}

/// English plural: enPlural(2, 'word', 'words') → "words".
String enPlural(int n, String one, String many) => n == 1 ? one : many;
