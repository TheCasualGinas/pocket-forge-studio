import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:pocket_forge/models/game_project.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

/// Dynamically registers imported TTF/OTF fonts into Flutter's engine
/// and provides universal multi-language Unicode fallback font chains.
class FontService {
  static final Set<String> _loadedFamilies = {
    'PocketForgeUnifont',
    'PocketForgeSans',
    'PocketForgeMono',
  };

  /// Universal fallback chain: GNU Unifont (65k+ BMP chars + symbols) -> DejaVu Sans -> OS CJK/Emoji.
  static const List<String> universalFallbacks = [
    'PocketForgeUnifont',
    'PocketForgeSans',
    'Noto Sans CJK SC',
    'Noto Color Emoji',
    'sans-serif',
  ];

  static Future<void> loadProjectFonts(GameProject project) async {
    for (final font in project.fonts) {
      await loadFont(font);
    }
  }

  static Future<void> loadFont(FontAsset font) async {
    if (font.isBuiltin) return;
    if (_loadedFamilies.contains(font.familyName)) return;
    if (font.fileBase64 == null || font.fileBase64!.isEmpty) return;

    try {
      final bytes = base64Decode(font.fileBase64!);
      final loader = FontLoader(font.familyName)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      _loadedFamilies.add(font.familyName);
    } catch (_) {
      // Ignore corrupt font files gracefully; universal fallback will render text.
    }
  }
}
