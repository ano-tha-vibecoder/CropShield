import 'package:flutter/material.dart';

import '../core/decision_policy.dart';
import '../core/strings.dart';
import '../services/app_services.dart';
import 'onboarding_screen.dart';
import 'shell.dart';

/// Field green on a warm off-white (light) or a deep green-black (dark).
/// Outcome colours (healthy, watch, disease, unsure) live in [Tones] so
/// every screen agrees in both themes.
const kLeaf = Color(0xFF2F7D4F);

ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final tones = dark ? Tones.dark : Tones.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: kLeaf,
    brightness: brightness,
    // The brand green is too dark to read on a dark background.
    primary: dark ? const Color(0xFF7FCB98) : kLeaf,
    surface: tones.paper,
  );
  final theme = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: tones.paper,
    extensions: [tones],
    // Large, high-contrast text: phones are used outdoors in sunlight.
    textTheme: const TextTheme(bodyMedium: TextStyle(fontSize: 16)),
    appBarTheme: AppBarTheme(
      backgroundColor: tones.paper,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: tones.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: tones.line),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
      side: BorderSide(color: tones.line),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: tones.card,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
    ),
  );
  // Built from the theme's title style so it keeps the platform font
  // (a bare TextStyle here has no font family).
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(
      titleTextStyle:
          theme.textTheme.titleLarge!.copyWith(fontSize: 22, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
  );
}

/// Background / foreground pairs for result outcomes and confidence bands,
/// plus the neutral surfaces. Read with `context.tones`.
@immutable
class Tones extends ThemeExtension<Tones> {
  const Tones({
    required this.paper,
    required this.card,
    required this.line,
    required this.healthy,
    required this.watch,
    required this.disease,
    required this.unsure,
  });

  final Color paper;
  final Color card;
  final Color line;
  final (Color, Color) healthy;
  final (Color, Color) watch;
  final (Color, Color) disease;
  final (Color, Color) unsure;

  static const light = Tones(
    paper: Color(0xFFF6F8F3),
    card: Colors.white,
    line: Color(0xFFE3E8E0),
    healthy: (Color(0xFFDCEBDD), Color(0xFF23603C)),
    watch: (Color(0xFFF6E7CB), Color(0xFF8A5A12)),
    disease: (Color(0xFFF4DDD5), Color(0xFF8E3524)),
    unsure: (Color(0xFFECEFEA), Color(0xFF4A5A4E)),
  );

  static const dark = Tones(
    paper: Color(0xFF101612),
    card: Color(0xFF19211B),
    line: Color(0xFF2C362F),
    healthy: (Color(0xFF1C3A26), Color(0xFF9BDDB0)),
    watch: (Color(0xFF3D2F12), Color(0xFFF2C77A)),
    disease: (Color(0xFF45201A), Color(0xFFF3A898)),
    unsure: (Color(0xFF262D28), Color(0xFFC3CEC6)),
  );

  (Color, Color) band(Band band) => switch (band) {
        Band.high => healthy,
        Band.medium => watch,
        Band.low => unsure,
      };

  @override
  Tones copyWith() => this;

  @override
  Tones lerp(Tones? other, double t) => t < 0.5 || other == null ? this : other;
}

/// Gives every screen the services without a DI framework.
class Services extends InheritedWidget {
  const Services({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Services>()!.services;

  @override
  bool updateShouldNotify(Services oldWidget) => oldWidget.services != services;
}

extension StringsX on BuildContext {
  Strings get s => Services.of(this).settings.strings;
  Tones get tones => Theme.of(this).extension<Tones>()!;
}

class CropShieldApp extends StatelessWidget {
  const CropShieldApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final settings = services.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Services(
        services: services,
        child: MaterialApp(
          // Material's own labels stay English; every CropShield string is
          // localised through Strings (no Material localisations exist for
          // chiShona or isiNdebele).
          title: 'CropShield',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: settings.themeMode,
          home:
              settings.onboarded ? Shell(key: ValueKey(settings.lang)) : OnboardingScreen(key: ValueKey(settings.lang)),
        ),
      ),
    );
  }
}
