import 'dart:ui' show Color;

const paletteSeeds = <int>[
  0x2455ce,
  0x0067ac,
  0x007b7e,
  0x18714b,
  0x64782e,
  0x745b13,
  0xb64e13,
  0xb22f42,
  0xb43979,
  0x8751ae,
  0x5653bc,
  0x505963,
];

String hexColor(int value) =>
    '#${(value & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';
Color opaque(int rgb) => Color(0xff000000 | (rgb & 0xffffff));
int? readRgb(Object? raw) =>
    raw is int && raw >= 0 && raw <= 0xffffff ? raw : null;
