import 'package:flutter/material.dart';

// Chess.com-inspired look: charcoal surfaces, board green accent,
// warm highlight yellow. Our own tokens, not a copy.
class AppColors {
  static const bg = Color(0xFF1B1A17);
  static const surface = Color(0xFF262421);
  static const surface2 = Color(0xFF302E2B);
  static const green = Color(0xFF81B64C); // primary action / brand green
  static const greenDark = Color(0xFF6A9B3D);
  static const boardLight = Color(0xFFEBECD0);
  static const boardDark = Color(0xFF739552);
  static const highlight = Color(0x99F6F669);
  static const moveDot = Color(0x55000000);
  static const text = Color(0xFFEDEDED);
  static const textDim = Color(0xFFA8A29A);
  static const gold = Color(0xFFE7B53B);
  static const silver = Color(0xFFC7CBD1);
  static const bronze = Color(0xFFCD8A55);
  static const danger = Color(0xFFCC5B4A);
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: AppColors.green,
      secondary: AppColors.green,
      surface: AppColors.surface,
    ),
    cardColor: AppColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          color: AppColors.text, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle:
            const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
  );
}
