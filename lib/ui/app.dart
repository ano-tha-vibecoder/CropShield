import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../services/app_services.dart';
import 'shell.dart';

/// Field green on a warm off-white. Outcome colours (healthy, watch,
/// disease, unsure) live in [OutcomeColors] so every screen agrees.
const kLeaf = Color(0xFF2F7D4F);
const kPaper = Color(0xFFF6F8F3);
const kLine = Color(0xFFE3E8E0);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kLeaf,
    primary: kLeaf,
    surface: kPaper,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: kPaper,
    // Large, high-contrast text: phones are used outdoors in sunlight.
    textTheme: const TextTheme(bodyMedium: TextStyle(fontSize: 16)),
    appBarTheme: const AppBarTheme(
      backgroundColor: kPaper,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Color(0xFF15241B)),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: kLine),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
      side: const BorderSide(color: kLine),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
    ),
  );
}

/// Background / foreground pairs for result outcomes and confidence bands.
class OutcomeColors {
  static const healthy = (Color(0xFFDCEBDD), Color(0xFF23603C));
  static const watch = (Color(0xFFF6E7CB), Color(0xFF8A5A12));
  static const disease = (Color(0xFFF4DDD5), Color(0xFF8E3524));
  static const unsure = (Color(0xFFECEFEA), Color(0xFF4A5A4E));
}

/// Gives every screen the services without a DI framework.
class Services extends InheritedWidget {
  const Services({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Services>()!.services;

  @override
  bool updateShouldNotify(Services oldWidget) => oldWidget.services != services;
}

extension StringsX on BuildContext {
  Strings get s => Services.of(this).settings.strings;
}

class CropShieldApp extends StatelessWidget {
  const CropShieldApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) => Services(
        services: services,
        child: MaterialApp(
          // Material's own labels stay English; every CropShield string is
          // localised through Strings (no Material localisations exist for
          // chiShona or isiNdebele).
          title: 'CropShield',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: Shell(key: ValueKey(services.settings.lang)),
        ),
      ),
    );
  }
}
