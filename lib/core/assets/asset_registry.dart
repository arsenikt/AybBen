import 'package:flutter/services.dart';

/// Knows which asset files really exist in the bundle.
///
/// Asset keys are written WITHOUT an extension (`assets/backgrounds/bg_home`),
/// so the artist can drop in `.png`, `.jpg` or `.webp` straight from Gemini.
/// A key that has no file resolves to `null` and the UI renders a placeholder.
class AssetRegistry {
  AssetRegistry._(this._byKey);

  static AssetRegistry instance = AssetRegistry._(const {});

  static const _imageExt = ['.webp', '.png', '.jpg', '.jpeg'];
  static const _audioExt = ['.mp3', '.ogg', '.wav', '.m4a'];

  final Map<String, String> _byKey;

  static Future<void> init() async {
    final map = <String, String>{};
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final path in manifest.listAssets()) {
        final dot = path.lastIndexOf('.');
        if (dot <= 0) continue;
        final ext = path.substring(dot).toLowerCase();
        if (!_imageExt.contains(ext) && !_audioExt.contains(ext)) continue;
        final key = path.substring(0, dot);
        // Prefer the first extension in the list if several variants exist.
        final existing = map[key];
        if (existing == null || _rank(ext) < _rank(existing.substring(existing.lastIndexOf('.')))) {
          map[key] = path;
        }
      }
    } catch (_) {
      // No manifest (e.g. in some tests) -> everything falls back to placeholders.
    }
    instance = AssetRegistry._(map);
  }

  static int _rank(String ext) {
    final i = _imageExt.indexOf(ext);
    return i >= 0 ? i : _imageExt.length + _audioExt.indexOf(ext);
  }

  /// Returns the real bundle path for [key] or `null` if the file is missing.
  String? resolve(String? key) {
    if (key == null || key.isEmpty) return null;
    final dot = key.lastIndexOf('.');
    final hasExt = dot > key.lastIndexOf('/');
    return _byKey[hasExt ? key.substring(0, dot) : key];
  }

  bool has(String? key) => resolve(key) != null;

  int get count => _byKey.length;
}
