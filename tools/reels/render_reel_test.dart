// Безоконный рендер кадров Reels. Запускается из tools/reels/build.py, вручную не нужен:
//
//   flutter test tools/reels/render_reel_test.dart --dart-define=PLAN=<plan.json>
//
// План задаёт спектакль, язык, длительности и имена видеофайлов. Кадры 1080×1920 уходят в ffmpeg без
// промежуточных PNG. Шрифты — из Windows.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aybben/core/l10n/l10n.dart';
import 'package:aybben/theater/play.dart';
import 'package:aybben/theater/reel.dart';
import 'package:aybben/theater/stage_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _planPath = String.fromEnvironment('PLAN');

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    final file = File('C:/Windows/Fonts/$f');
    if (file.existsSync()) loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  testWidgets('render reel frames', skip: _planPath.isEmpty, timeout: Timeout.none, (tester) async {
    final plan = jsonDecode(File(_planPath).readAsStringSync()) as Map<String, dynamic>;
    final raw = jsonDecode(File(TheaterData.path).readAsStringSync()) as Map<String, dynamic>;
    // Крючки и подписи роликов лежат вне репозитория и подмешиваются только на время рендера.
    final reels = jsonDecode(File(plan['reels'] as String).readAsStringSync()) as Map<String, dynamic>;
    for (final p in (raw['plays'] as List).cast<Map<String, dynamic>>()) {
      p['reel'] = reels[p['id']];
    }
    final data = TheaterData.fromJson(raw);
    final play = data.byId(plan['play'] as String)!;
    final fps = plan['fps'] as int;

    await tester.runAsync(() async {
      await _font('Reel', ['segoeuib.ttf', 'seguibl.ttf', 'seguisb.ttf', 'segoeui.ttf']);
      await _font('ReelArm', ['sylfaen.ttf']);
      await _font('ReelEmoji', ['seguiemj.ttf', 'seguisym.ttf']);
    });

    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    const fallback = ['ReelArm', 'ReelEmoji'];
    final frame = ValueNotifier<Widget>(const SizedBox.expand());
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Reel', fontFamilyFallback: fallback),
        home: RepaintBoundary(
          key: key,
          child: DefaultTextStyle(
            style: const TextStyle(fontFamily: 'Reel', fontFamilyFallback: fallback, decoration: TextDecoration.none),
            child: ValueListenableBuilder<Widget>(valueListenable: frame, builder: (_, w, _) => w),
          ),
        ),
      ),
    );

    // Все картинки декодируются заранее, иначе первые кадры выйдут пустыми.
    final context = tester.element(find.byType(RepaintBoundary).first);
    await tester.runAsync(() async {
      for (final k in {...play.images, 'backgrounds/bg_home', 'ui/ui_logo'}) {
        await precacheImage(AssetImage('assets/$k.webp'), context);
      }
    });

    final beats = reelBeats(play);
    for (final job in (plan['jobs'] as List).cast<Map<String, dynamic>>()) {
      L10n.lang = LearnerLang.values.byName(job['lang'] as String);
      final video = job['video'] as String;
      final dur = (job['dur'] as num).toDouble();
      final index = job['beat'] as int; // -1 — финальный кадр с призывом
      final hookId = job['hook'] as String?;
      final hook = hookId == null ? null : play.reel.hooks.firstWhere((h) => h.id == hookId);
      final beat = index < 0 ? null : beats[index];
      final frames = (dur * fps).round();
      late Process ffmpeg;
      late Future<String> errors;
      await tester.runAsync(() async {
        ffmpeg = await Process.start('ffmpeg', [
          '-v', 'error', '-y', //
          '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '1080x1920', '-framerate', '$fps', '-i', '-',
          '-c:v', 'libx264', '-crf', '19', '-preset', 'medium', '-pix_fmt', 'yuv420p', video,
        ]);
        errors = ffmpeg.stderr.transform(utf8.decoder).join();
        ffmpeg.stdout.drain<void>();
      });
      for (var f = 0; f < frames; f++) {
        final t = f / fps;
        // Новый ключ не нужен: кадр — чистая функция от времени.
        frame.value = beat == null ? ReelCta(play: play, t: t) : ReelFrame(beat: beat, t: t, dur: dur, hook: hook);
        await tester.pump();
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 3);
          final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          image.dispose();
          ffmpeg.stdin.add(pixels!.buffer.asUint8List());
          await ffmpeg.stdin.flush();
        });
      }
      await tester.runAsync(() async {
        await ffmpeg.stdin.close();
        final code = await ffmpeg.exitCode;
        expect(code, 0, reason: await errors);
      });
      // ignore: avoid_print
      print('${job['lang']} бит $index${hookId ?? ''}: $frames кадров');
    }
    L10n.lang = LearnerLang.ru;
    expect(kReelUrl, isNotEmpty);
  });
}
