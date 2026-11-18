import 'package:material_ui/material_ui.dart';

/// Agon color tokens: near-black tactic board + gold accents + Pro yellow.
abstract final class AppColors {
  static const background = Color(0xFF0B0B0D);
  static const surface = Color(0xFF1C1C20);
  static const surfaceHigh = Color(0xFF26262B);
  static const stroke = Color(0x33FFFFFF);
  static const grid = Color(0x14FFFFFF);
  static const doodle = Color(0x1FFFFFFF);

  static const gold = Color(0xFFD9A93B);
  static const goldLight = Color(0xFFF3CF6A);
  static const goldDark = Color(0xFF8A6418);
  static const proYellow = Color(0xFFFFD60A);

  static const textPrimary = Color(0xFFF5F5F7);
  static const textSecondary = Color(0xFFA1A1A8);
  static const textMuted = Color(0xFF6B6B73);

  static const success = Color(0xFF34C759);
  static const danger = Color(0xFFFF453A);
  static const warning = Color(0xFFFF9F0A);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldLight, gold, goldDark],
  );
}
