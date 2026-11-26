import 'package:flutter/material.dart';

import 'services/app_services.dart';
import 'services/crash_log.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await CrashLog.install();
  } catch (_) {
    // No log is better than no app.
  }
  runApp(const Bootstrap());
}

/// Loads strings, model, advice and history once, then hands over to the app.
/// A missing or mismatched model stops here: the app refuses to diagnose.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});

  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  late final Future<AppServices> _init = () async {
    try {
      final settings = await AppSettings.load();
      return await AppServices.init(settings);
    } catch (e, st) {
      CrashLog.instance?.record(e, st, context: 'startup');
      rethrow;
    }
  }();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppServices>(
      future: _init,
      builder: (context, snap) {
        if (snap.hasData) return CropShieldApp(services: snap.data!);
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          darkTheme: buildTheme(Brightness.dark),
          home: Scaffold(
            body: Center(
              child: snap.hasError
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      // Plain English on purpose: strings may be what failed to load.
                      child: Text('CropShield cannot start.\n\n${snap.error}', textAlign: TextAlign.center),
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        );
      },
    );
  }
}
