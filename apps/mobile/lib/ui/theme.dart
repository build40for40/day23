import 'package:flutter/material.dart';

/// Calm, high contrast and large: dark ink on warm paper and one green for
/// the button. No red anywhere.
abstract final class Calm {
  static const paper = Color(0xFFF7F4EC);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14213D);
  static const soft = Color(0xFF46506A);
  static const go = Color(0xFF1F6F4A);
}

ThemeData calmTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Calm.go,
    surface: Calm.paper,
    onSurface: Calm.ink,
    primary: Calm.go,
    onPrimary: Colors.white,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Calm.paper,
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        fontSize: 36,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: Calm.ink,
      ),
      titleLarge: TextStyle(fontSize: 22, color: Calm.soft),
      bodyLarge: TextStyle(fontSize: 20, color: Calm.ink),
      bodyMedium: TextStyle(fontSize: 17, color: Calm.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Calm.go,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}

/// A small heading inside a sheet.
class Label extends StatelessWidget {
  const Label(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Calm.soft,
      ),
    ),
  );
}
