import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../services/crash_log.dart';
import 'app.dart';
import 'onboarding_screen.dart';
import 'parity_screen.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  /// Shares the on-phone error log; the farmer picks the app (WhatsApp,
  /// email...). Only error text and versions, no photos or locations.
  Future<void> _sendErrorReport() async {
    final log = CrashLog.instance;
    if (log == null || !log.hasEntries) return;
    final services = Services.of(context);
    await Share.shareXFiles(
      [XFile(log.file.path, mimeType: 'text/plain')],
      text: 'CropShield error report. Model ${services.model.version}.',
    );
    if (!mounted) return;
    log.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final services = Services.of(context);
    final policy = services.model.policy;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('about_title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.t('about_body')),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('model_version')),
            subtitle: Text(services.model.version),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('classes_supported')),
            subtitle: Text('${services.labels.length}'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.t('thresholds')),
            subtitle: Text(policy.isCalibrated ? policy.calibratedOn! : s.t('thresholds_provisional')),
          ),
          const Divider(height: 32),
          Text(s.t('appearance'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(s.t('theme_system'))),
              ButtonSegment(value: ThemeMode.light, label: Text(s.t('theme_light'))),
              ButtonSegment(value: ThemeMode.dark, label: Text(s.t('theme_dark'))),
            ],
            selected: {services.settings.themeMode},
            onSelectionChanged: (v) => services.settings.setThemeMode(v.first),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(IconlyLight.paper),
            title: Text(s.t('how_to_use')),
            onTap: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen(replay: true))),
          ),
          if (CrashLog.instance?.hasEntries ?? false)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(IconlyLight.danger),
              title: Text(s.t('send_error_report')),
              subtitle: Text(s.t('send_error_report_sub')),
              onTap: _sendErrorReport,
            ),
          const Divider(height: 32),
          Text(s.t('disclaimer')),
          if (kDebugMode) ...[
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(IconlyLight.tickSquare),
              label: const Text('Golden-set parity check (debug)'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ParityScreen())),
            ),
          ],
        ],
      ),
    );
  }
}
