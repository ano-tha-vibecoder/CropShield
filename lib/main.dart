import 'package:flutter/material.dart';

import 'services/app_services.dart';
import 'ui/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
    final settings = await AppSettings.load();
    return AppServices.init(settings);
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
          home: Scaffold(
            body: Center(
              child: snap.hasError
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      // Plain English on purpose: strings may be what failed to load.
                      child: Text('CropShield cannot start.\n\n${snap.error}',
                          textAlign: TextAlign.center),
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        );
      },
    );
  }
}
