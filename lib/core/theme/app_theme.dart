import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color primaryColor = Color(0xFF14532D);
  static const Color accentColor = Color(0xFFB7F34A);
  static const Color backgroundColor = Color(0xFFF7F9F4);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: backgroundColor,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        primary: primaryColor,
        secondary: accentColor,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundColor,
        foregroundColor: primaryColor,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}
