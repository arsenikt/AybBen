import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app.dart';
import 'core/assets/asset_registry.dart';
import 'features/meta/player_state.dart';
import 'features/vocab/vocab_state.dart';
import 'games/games.dart';
import 'theater/play.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));

  // On desktop the default folder is the user's Documents: keep the saves in our own subfolder.
  await Hive.initFlutter(defaultTargetPlatform == TargetPlatform.windows ? 'AybBen' : null);
  await Hive.openBox(kPlayerBox);
  await Hive.openBox(kVocabBox);
  await AssetRegistry.init();
  await TheaterData.load();
  registerBuiltInGames();

  runApp(const ProviderScope(child: AybBenApp()));
}
