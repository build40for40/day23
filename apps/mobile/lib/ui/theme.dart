import 'package:flutter/material.dart';

/// The Kitchen Radio brand (`brand/brand.json`): a rich casing around a cream
/// card, walnut ink instead of black, and teal only for the one thing to
/// press. No red anywhere, and never pure white or black.
abstract final class Brand {
  // Base
  static const cream = Color(0xFFFFFDF8);
  static const paper = Color(0xFFF5EFE4);
  static const oat = Color(0xFFF1E9DA);
  static const line = Color(0xFFE2D8C8);
  static const oxblood = Color(0xFF4A1420);

  // Anchor
  static const walnutInk = Color(0xFF1F1A14);
  static const bark = Color(0xFF5E554A);
  static const roseOat = Color(0xFFE3C9B8);

  // Accent
  static const teal = Color(0xFF0E6B68);
  static const deepTeal = Color(0xFF0E4F4C);
  static const tealMist = Color(0xFFDCEDEA);
  static const brass = Color(0xFFC9A24A);
  static const toffee = Color(0xFF7A3F08);
  static const toffeeMist = Color(0xFFF8E7CF);
}

/// The person's screen in one set of colours: the day face, or the night
/// face after 8pm. Same layout, deeper colours.
class Face {
  const Face._({
    required this.casing,
    required this.casingText,
    required this.casingText2,
    required this.hairline,
    required this.card,
    required this.text,
    required this.text2,
    required this.pill,
    required this.done,
    required this.doneText,
    required this.halo,
    required this.icon,
  });

  static const day = Face._(
    casing: Brand.oxblood,
    casingText: Brand.paper,
    casingText2: Brand.roseOat,
    hairline: Brand.brass,
    card: Brand.cream,
    text: Brand.walnutInk,
    text2: Brand.bark,
    pill: Brand.oat,
    done: Brand.teal,
    doneText: Brand.cream,
    halo: Brand.tealMist,
    icon: Brand.deepTeal,
  );

  static const night = Face._(
    casing: Color(0xFF2A0B12),
    casingText: Brand.paper,
    casingText2: Color(0xFFC9B8A8),
    hairline: Color(0xFF8A6E33),
    card: Color(0xFF3D141E),
    text: Brand.paper,
    text2: Color(0xFFC9B8A8),
    pill: Color(0xFF4A1E28),
    done: Color(0xFF6FC3BC),
    doneText: Color(0xFF2A0B12),
    halo: Color(0xFF1F3533),
    icon: Color(0xFF6FC3BC),
  );

  /// The night face runs from 8pm until 6am, UK time.
  static Face at(int ukHour) => ukHour >= 20 || ukHour < 6 ? night : day;

  final Color casing;
  final Color casingText;
  final Color casingText2;
  final Color hairline;
  final Color card;
  final Color text;
  final Color text2;
  final Color pill;
  final Color done;
  final Color doneText;
  final Color halo;
  final Color icon;
}

/// Older name for the family and setup screens' colours, kept so they read
/// the brand without a rename.
abstract final class Calm {
  static const paper = Brand.paper;
  static const card = Brand.cream;
  static const ink = Brand.walnutInk;
  static const soft = Brand.bark;
  static const go = Brand.teal;
}

/// Stroke icons for each card: one per card, never emoji on the person's
/// screen.
IconData cardIcon(String card) => switch (card) {
  // Drawn as a capsule by [Capsule]: Material's medicine icons all carry a
  // medical cross, which the brand rules out.
  'medicine' => Icons.circle_outlined,
  'water' => Icons.water_drop_outlined,
  'food' => Icons.restaurant_outlined,
  'walk' => Icons.directions_walk_outlined,
  'wash' => Icons.shower_outlined,
  'dress' => Icons.checkroom_outlined,
  'out' => Icons.door_front_door_outlined,
  _ => Icons.star_outline_rounded,
};

/// The medicine card's icon: a stroke capsule at 45 degrees, with no cross.
class Capsule extends StatelessWidget {
  const Capsule({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _CapsulePainter(color)),
  );
}

class _CapsulePainter extends CustomPainter {
  _CapsulePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.08
      ..strokeCap = StrokeCap.round;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-0.785398);
    final body = Rect.fromCenter(
      center: Offset.zero,
      width: s * 0.84,
      height: s * 0.36,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(s * 0.18)),
        paint,
      )
      ..drawLine(Offset(0, -s * 0.18), Offset(0, s * 0.18), paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_CapsulePainter old) => old.color != color;
}

/// A card's icon, as a widget.
Widget cardGlyph(String card, {required double size, required Color color}) =>
    card == 'medicine'
    ? Capsule(size: size, color: color)
    : Icon(cardIcon(card), size: size, color: color);

ThemeData calmTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.teal,
    surface: Brand.paper,
    onSurface: Brand.walnutInk,
    primary: Brand.teal,
    onPrimary: Brand.cream,
    secondary: Brand.oxblood,
    onSecondary: Brand.paper,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: Brand.oxblood,
      foregroundColor: Brand.paper,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: Brand.paper,
      ),
    ),
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        fontSize: 36,
        height: 1.1,
        fontWeight: FontWeight.w700,
        color: Brand.walnutInk,
      ),
      titleLarge: TextStyle(fontSize: 22, color: Brand.bark),
      bodyLarge: TextStyle(fontSize: 19, color: Brand.walnutInk),
      bodyMedium: TextStyle(fontSize: 17, color: Brand.walnutInk),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.teal,
        foregroundColor: Brand.cream,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Brand.cream,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Brand.bark, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Brand.bark, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Brand.teal, width: 2),
      ),
    ),
    dividerColor: Brand.line,
    // Sheets and dialogs on paper, without Material's tint.
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Brand.paper,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Brand.paper,
      surfaceTintColor: Colors.transparent,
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
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Brand.bark,
      ),
    ),
  );
}
