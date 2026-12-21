import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Exact tokens from the web app's globals.css (--g-*), light + dark.
@immutable
class G extends ThemeExtension<G> {
  const G({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.elevated,
    required this.border,
    required this.text,
    required this.muted,
    required this.primary,
    required this.hover,
    required this.dark,
  });
  final Color bg, surface, surfaceAlt, elevated, border, text, muted, primary, hover;
  final bool dark;

  static const light = G(
    bg: Color(0xFFFFF7EC),
    surface: Color(0xFFF8EFDD),
    surfaceAlt: Color(0xFFFFFFFF),
    elevated: Color(0xFFFFFFFF),
    border: Color(0xFFE9DFC8),
    text: Color(0xFF2A2150),
    muted: Color(0xFF5B5675),
    primary: Color(0xFF5B21B6),
    hover: Color(0xFFEDE3FF),
    dark: false,
  );
  static const darkTheme = G(
    bg: Color(0xFF131314),
    surface: Color(0xFF1E1C26),
    surfaceAlt: Color(0xFF18171F),
    elevated: Color(0xFF262332),
    border: Color(0xFF3A354D),
    text: Color(0xFFE8E5F5),
    muted: Color(0xFFC2BDD6),
    primary: Color(0xFFA78BFA),
    hover: Color(0xFF2D283E),
    dark: true,
  );

  // Fixed accents (tailwind: allergy / success / warning)
  static const allergy = Color(0xFFDC2626);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);

  static const pillGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5B21B6), Color(0xFF5B21B6), Color(0xFF4C1D95)],
  );

  LinearGradient get heroGradient => dark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E293B), Color(0xFF2E1065), Color(0xFF3B0764)],
          stops: [0, .55, 1])
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDBEAFE), Color(0xFFEDE9FE), Color(0xFFFBCFE8)],
          stops: [0, .5, 1]);

  /// stat-card-gradient-{purple,green,amber}
  LinearGradient statGradient(String kind) {
    final c = switch (kind) {
      'green' => (const Color(0xFFD1FAE5), const Color(0xFF10B981)),
      'amber' => (const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
      _ => (const Color(0xFFEDE9FE), const Color(0xFF7C3AED)),
    };
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: dark
          ? [c.$2.withValues(alpha: .15), const Color(0xFF262332).withValues(alpha: .95)]
          : [c.$1.withValues(alpha: .6), Colors.white.withValues(alpha: .9)],
    );
  }

  List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: dark ? const Color(0x73000000) : const Color(0xFFE9DFC8),
          blurRadius: dark ? 24 : 0,
          offset: dark ? const Offset(0, 4) : const Offset(0, 3),
        ),
      ];

  @override
  G copyWith() => this;
  @override
  G lerp(ThemeExtension<G>? other, double t) => t < .5 ? this : (other as G);
}

extension GX on BuildContext {
  G get g => Theme.of(this).extension<G>()!;
}

ThemeData buildTheme(bool dark) {
  final g = dark ? G.darkTheme : G.light;
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF5B21B6),
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: g.primary,
      surface: g.bg,
    ),
    scaffoldBackgroundColor: g.bg,
    canvasColor: g.bg,
    dividerColor: g.border,
    extensions: [g],
    textTheme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light)
        .textTheme
        .apply(fontFamily: 'Nunito', bodyColor: g.text, displayColor: g.text),
    primaryTextTheme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light).primaryTextTheme.apply(fontFamily: 'Nunito'),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: g.surfaceAlt,
      hintStyle: TextStyle(color: g.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: g.border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: g.border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: g.primary)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class ThemeModeNotifier extends StateNotifier<bool> {
  ThemeModeNotifier() : super(false) {
    SharedPreferences.getInstance().then((p) => state = p.getBool('dark') ?? false);
  }
  Future<void> toggle() async {
    state = !state;
    (await SharedPreferences.getInstance()).setBool('dark', state);
  }
}

final darkModeProvider = StateNotifierProvider<ThemeModeNotifier, bool>((_) => ThemeModeNotifier());
