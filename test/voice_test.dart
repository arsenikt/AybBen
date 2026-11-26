import 'dart:io';

import 'package:aybben/core/audio/voice.dart';
import 'package:aybben/data/armenian_alphabet.dart';
import 'package:aybben/data/memes.dart';
import 'package:aybben/games/sentence_builder/sentence_builder_game.dart';
import 'package:aybben/games/yerevan_reaction/yerevan_reaction_game.dart';
import 'package:flutter_test/flutter_test.dart';

import 'course_test.dart' show loadCourse;

void main() {
  test('keys and hashes match tools/voice/build_voice.py', () {
    expect(VoiceService.keyOf('Ա ա'), 'ա');
    expect(VoiceService.keyOf('  Բարև,   ախպեր! '), 'բարև ախպեր');
    expect(VoiceService.keyOf('Ո՞նց ես'), 'ո՞նց ես');
    expect(VoiceService.keyOf('hello'), '');
    // Values printed by `py tools/voice/build_voice.py --list`.
    expect(VoiceService.hashOf('ա'), '92b6a443');
    expect(VoiceService.hashOf('մամա'), '37b8067d');
    expect(VoiceService.hashOf(VoiceService.keyOf(VoiceService.sample)), 'f99c4cad');
  });

  test('every letter, word, phrase, sentence and tile is voiced by both voices', () {
    final course = loadCourse();
    final texts = <String>{
      VoiceService.sample,
      for (final l in armenianAlphabet) l.pair,
      for (final u in course.units) ...[
        for (final w in [...u.words, ...u.phrases]) w.hy,
        for (final s in u.sentences) ...[s['hy'] as String, ...sentenceTiles(s['hy'] as String)],
        for (final g in u.gaps) g.q.replaceAll('___', g.a),
      ],
      for (final m in memeCatalog) m.armenian,
    };
    // Handcrafted scenes: everything the choice beats would read aloud.
    for (final scene in course.scenes.values.where((s) => s['type'] == 'yerevan_reaction')) {
      for (final b in ReactionLevel.fromJson(scene).beats.whereType<ChoiceBeat>()) {
        texts.addAll([b.say, b.sayAfter].whereType<String>());
      }
    }
    final missing = [
      for (final t in texts)
        for (final g in VoiceGender.values)
          if (!File('${VoiceService.assetKey(t, g)}.mp3').existsSync()) '${g.folder}: $t',
    ];
    expect(missing, isEmpty);
  });
}
