import 'package:flutter/material.dart';

/// Exact Spotify dark mode color palette.
abstract final class AppColors {
  static const Color background = Color(0xFF121212);
  static const Color surface = Color(0xFF181818);
  static const Color elevated = Color(0xFF282828);
  static const Color pressed = Color(0xFF2A2A2A);

  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB3B3B3);
  static const Color iconSubdued = Color(0xFFA7A7A7);

  static const Color accentGreen = Color(0xFF1DB954);
  static const Color divider = Color(0xFF282828);
  static const Color error = Color(0xFFE22134);
  static const Color black = Color(0xFF000000);

  // Full player & Liked Songs gradients
  static const Color playerDefaultTint = Color(0xFF3A3A3A);
  static const Color likedGradientStart = Color(0xFF450AF5);
  static const Color likedGradientMid = Color(0xFF6E5AE6);
  static const Color likedGradientEnd = Color(0xFFC4EFD9);

  // Browse category tile palette (Search screen)
  static const List<Color> browseTilePalette = [
    Color(0xFF8D67AB),
    Color(0xFF1E3264),
    Color(0xFFBA5D07),
    Color(0xFF608108),
    Color(0xFF0D73EC),
    Color(0xFFE13300),
  ];
}
