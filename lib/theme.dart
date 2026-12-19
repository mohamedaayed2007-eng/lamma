import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kViolet = Color(0xFF6C4DFF);
const kTeal = Color(0xFF00C2A8);
const kGradient = LinearGradient(
  colors: [Color(0xFF7B5CFF), Color(0xFF4F7BFF)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

class LammaTheme {
  final String id, name;
  final Color c1, c2;
  const LammaTheme(this.id, this.name, this.c1, this.c2);
}

const kThemes = <LammaTheme>[
  LammaTheme('violet', 'بنفسجي', Color(0xFF7B5CFF), Color(0xFF4F7BFF)),
  LammaTheme('pink', 'وردي', Color(0xFFFF6B9A), Color(0xFFFF9A5C)),
  LammaTheme('teal', 'فيروزي', Color(0xFF00C2A8), Color(0xFF4FC3F7)),
  LammaTheme('sunset', 'غروب', Color(0xFFFFB347), Color(0xFFFF6B6B)),
  LammaTheme('royal', 'ملكي', Color(0xFF9B5DE5), Color(0xFFF15BB5)),
  LammaTheme('forest', 'أخضر', Color(0xFF2EC4B6), Color(0xFF6C4DFF)),
  LammaTheme('ocean', 'محيط', Color(0xFF1B5EE8), Color(0xFF00B8D9)),
  LammaTheme('night', 'ليلي', Color(0xFF3B3F5C), Color(0xFF6C4DFF)),
];

class Wallpaper {
  final String id, name;
  final List<Color>? colors;
  const Wallpaper(this.id, this.name, this.colors);
}

const kWallpapers = <Wallpaper>[
  Wallpaper('default', 'افتراضي', null),
  Wallpaper('violet', 'بنفسجي', [Color(0xFFEDE7FF), Color(0xFFDCE6FF)]),
  Wallpaper('peach', 'خوخي', [Color(0xFFFFE9E0), Color(0xFFFFD9EC)]),
  Wallpaper('mint', 'نعناعي', [Color(0xFFDFFFF7), Color(0xFFE3F2FD)]),
  Wallpaper('sunny', 'مشمس', [Color(0xFFFFF4D6), Color(0xFFFFE0C2)]),
  Wallpaper('night', 'ليلي', [Color(0xFF1B1D2A), Color(0xFF24263A)]),
  Wallpaper('rose', 'ورد', [Color(0xFFFFE4EC), Color(0xFFF3E5F5)]),
  Wallpaper('sky', 'سماء', [Color(0xFFE1F5FE), Color(0xFFE8EAF6)]),
];

class AppSettings extends ChangeNotifier {
  ThemeMode mode = ThemeMode.system;
  String themeId = 'violet';
  String wallpaperId = 'default';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final m = p.getString('mode');
      if (m == 'light') mode = ThemeMode.light;
      if (m == 'dark') mode = ThemeMode.dark;
      if (m == 'system') mode = ThemeMode.system;
      themeId = p.getString('themeId') ?? themeId;
      wallpaperId = p.getString('wallpaperId') ?? wallpaperId;
      if (!kThemes.any((t) => t.id == themeId)) themeId = 'violet';
      if (!kWallpapers.any((w) => w.id == wallpaperId)) wallpaperId = 'default';
    } catch (_) {}
    notifyListeners();
  }

  LammaTheme get palette =>
      kThemes.firstWhere((t) => t.id == themeId, orElse: () => kThemes.first);

  LinearGradient get gradient => LinearGradient(
        colors: [palette.c1, palette.c2],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  Wallpaper get wallpaper =>
      kWallpapers.firstWhere((w) => w.id == wallpaperId,
          orElse: () => kWallpapers.first);

  Future<void> setMode(ThemeMode m) async {
    mode = m;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('mode', m.name);
    } catch (_) {}
  }

  Future<void> setTheme(String id) async {
    themeId = id;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('themeId', id);
    } catch (_) {}
  }

  Future<void> setWallpaper(String id) async {
    wallpaperId = id;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('wallpaperId', id);
    } catch (_) {}
  }
}

final settings = AppSettings();

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final base = ThemeData(brightness: b, useMaterial3: true);
  final palette = settings.palette;
  final scheme = ColorScheme.fromSeed(seedColor: palette.c1, brightness: b);
  final bg = dark ? const Color(0xFF0E0F14) : const Color(0xFFF6F5FB);
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.cairo(
          fontSize: 26, fontWeight: FontWeight.w800, color: scheme.onSurface),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
