import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';

import '../core/strings.dart';
import 'app.dart';

/// First run: pick a language, then three short pages on how to get a
/// useful result and what the result means. Also opened from About.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.replay = false});

  /// Opened again from About: closing returns there instead of to Home.
  final bool replay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _steps = [
    (IconlyBold.category, 'onb_crop_title', 'onb_crop_body'),
    (IconlyBold.camera, 'onb_photo_title', 'onb_photo_body'),
    (IconlyBold.shieldDone, 'onb_result_title', 'onb_result_body'),
  ];

  int get _count => _steps.length + 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (widget.replay) {
      Navigator.pop(context);
    } else {
      await Services.of(context).settings.setOnboarded(true);
    }
  }

  void _next() => _page == _count - 1
      ? _finish()
      : _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final last = _page == _count - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: Visibility(
              visible: !last,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: TextButton(onPressed: _finish, child: Text(s.t('onb_skip'))),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                const _LanguagePage(),
                for (final (icon, title, body) in _steps) _InfoPage(icon: icon, title: s.t(title), body: s.t(body)),
              ],
            ),
          ),
          Semantics(
            label: s.t('onb_progress', {'n': '${_page + 1}', 'total': '$_count'}),
            child: ExcludeSemantics(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? Theme.of(context).colorScheme.primary : context.tones.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _next,
                child: Text(s.t(last ? 'onb_start' : 'onb_next'), style: const TextStyle(fontSize: 17)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _LanguagePage extends StatelessWidget {
  const _LanguagePage();

  @override
  Widget build(BuildContext context) {
    final settings = Services.of(context).settings;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        const SizedBox(height: 24),
        Icon(IconlyBold.shieldDone, size: 64, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 16),
        Text('CropShield',
            textAlign: TextAlign.center, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(context.s.t('onb_welcome'), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        // Always shown in their own language so anyone can find theirs.
        RadioGroup<String>(
          groupValue: settings.lang,
          onChanged: (v) => settings.setLanguage(v!),
          child: Column(children: [
            for (final e in supportedLanguages.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: RadioListTile<String>(
                    value: e.key,
                    title: Text(e.value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

class _InfoPage extends StatelessWidget {
  const _InfoPage({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      children: [
        const SizedBox(height: 48),
        Center(
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, size: 52, color: scheme.onPrimaryContainer),
          ),
        ),
        const SizedBox(height: 32),
        Semantics(
          header: true,
          child: Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
        Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.4)),
      ],
    );
  }
}
