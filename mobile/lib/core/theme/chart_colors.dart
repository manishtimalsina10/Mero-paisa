import 'package:flutter/material.dart';

/// Validated categorical palette (fixed hue order, never cycled -- see the
/// dataviz skill's palette.md). Used for category-breakdown bars, where each
/// bar is a distinct category identity. Beyond 7 categories, the remainder
/// folds into a neutral "Other" bucket rather than reusing a hue.
class ChartColors {
  static const _light = [
    Color(0xFF2a78d6), // blue
    Color(0xFFeb6834), // orange
    Color(0xFF1baf7a), // aqua
    Color(0xFFeda100), // yellow
    Color(0xFFe87ba4), // magenta
    Color(0xFF008300), // green
    Color(0xFF4a3aa7), // violet
  ];

  static const _dark = [
    Color(0xFF3987e5),
    Color(0xFFd95926),
    Color(0xFF199e70),
    Color(0xFFc98500),
    Color(0xFFd55181),
    Color(0xFF008300),
    Color(0xFF9085e9),
  ];

  static const int maxCategoricalSlots = 7;

  static List<Color> categorical(Brightness brightness) => brightness == Brightness.dark ? _dark : _light;

  static Color other(Brightness brightness) =>
      brightness == Brightness.dark ? const Color(0xFF6b6a63) : const Color(0xFF9a9890);
}
