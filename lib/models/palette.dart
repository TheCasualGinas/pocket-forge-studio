import 'package:flutter/material.dart';

/// Curated 32-color pixel-art palette inspired by Endesga-32 & PICO-8.
/// Supports crisp retro RPG, platformer, sci-fi, and dark-dungeon aesthetics.
class RetroPalette {
  static const List<int> default32 = [
    0xFF181425, // 0: Deep void ink
    0xFF262B44, // 1: Dark slate navy
    0xFF3A4466, // 2: Steel blue
    0xFF5A6988, // 3: Muted slate
    0xFF8B9BB4, // 4: Silver grey
    0xFFC0CBDC, // 5: Pale mist
    0xFFFFFFFF, // 6: Pure white
    0xFFFF0044, // 7: Crimson red
    0xFFE43B44, // 8: Ruby red
    0xFFF77622, // 9: Bright orange
    0xFFFEAE34, // 10: Golden amber
    0xFFFEE761, // 11: Sun yellow
    0xFF63C74D, // 12: Leaf green
    0xFF3E8948, // 13: Forest green
    0xFF265C42, // 14: Deep pine
    0xFF193C3E, // 15: Dark teal
    0xFF124E89, // 16: Ocean blue
    0xFF0099DB, // 17: Sky blue
    0xFF2CE8F5, // 18: Electric cyan
    0xFF68386C, // 19: Plum purple
    0xFFB55088, // 20: Berry magenta
    0xFFF6757A, // 21: Coral pink
    0xFFE8B796, // 22: Light skin / sand
    0xFFC28569, // 23: Warm tan
    0xFF8A4836, // 24: Terracotta brown
    0xFF57292A, // 25: Dark wood
    0xFF3E2731, // 26: Espresso brown
    0xFF733E39, // 27: Brick brown
    0xFFBE4A2F, // 28: Burnt rust
    0xFFD77643, // 29: Ochre orange
    0xFFEAD4AA, // 30: Cream parchment
    0xFFA22633, // 31: Blood crimson
  ];

  static Color colorAt(List<int> palette, int index) {
    if (index < 0) return Colors.transparent;
    if (index >= palette.length) return Color(default32[index % default32.length]);
    return Color(palette[index]);
  }
}
