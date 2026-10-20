import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';

import 'app.dart';
import 'parity_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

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
            subtitle: Text(policy.isCalibrated
                ? policy.calibratedOn!
                : s.t('thresholds_provisional')),
          ),
          const Divider(height: 32),
          Text(s.t('disclaimer')),
          if (kDebugMode) ...[
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(IconlyLight.tickSquare),
              label: const Text('Golden-set parity check (debug)'),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ParityScreen())),
            ),
          ],
        ],
      ),
    );
  }
}
