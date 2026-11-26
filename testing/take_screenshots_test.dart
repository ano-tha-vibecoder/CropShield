// Renders the real app screens with sample scans and saves phone-sized
// PNGs (1080 x 1920). Not part of the normal test run.
//
//   flutter test testing/take_screenshots_test.dart
//
// Output: $SCREENSHOT_DIR, default build/screenshots. Leaf photos come
// from the built dataset's test split. These are previews: Play Store
// screenshots should be taken on a real phone (see store/PLAY_CONSOLE.md).

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cropshield/core/decision_policy.dart';
import 'package:cropshield/core/labels.dart';
import 'package:cropshield/core/scan_record.dart';
import 'package:cropshield/core/treatment.dart';
import 'package:cropshield/services/app_services.dart';
import 'package:cropshield/services/classifier.dart';
import 'package:cropshield/services/scan_repository.dart';
import 'package:cropshield/services/voice.dart';
import 'package:cropshield/ui/app.dart';
import 'package:cropshield/ui/field_check_screen.dart';
import 'package:cropshield/ui/result_screen.dart';
import 'package:cropshield/ui/shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _size = Size(1080, 1920);
const _dpr = 2.625;
final _out = Directory(Platform.environment['SCREENSHOT_DIR'] ?? 'build/screenshots');
const _photos = '../CropShield Data/dataset_classification_grouped/test';

Future<void> _loadFonts() async {
  // Tests draw text as boxes unless real fonts are loaded.
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
  // 'FlutterTest' is what tests use for styles that name no family; on a
  // phone those get the system font, Roboto.
  for (final family in ['Roboto', 'FlutterTest']) {
    final roboto = FontLoader(family);
    for (final f in Directory('${artifacts.path}/material_fonts').listSync()) {
      if (f.path.contains('roboto') && f.path.endsWith('.ttf')) {
        roboto.addFont(Future.value(ByteData.sublistView(File(f.path).readAsBytesSync())));
      }
    }
    await roboto.load();
  }
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Copies the first test-split photo of [label] to [dir]; null if missing.
String? _photo(String label, Directory dir, [int nth = 0]) {
  final src = Directory('$_photos/$label');
  if (!src.existsSync()) return null;
  final files = src.listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));
  final f = files[nth.clamp(0, files.length - 1)];
  return f.copySync('${dir.path}/${label}_$nth.jpg').path;
}

void main() {
  testWidgets('screenshots', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('cropshield_shots');
    _out.createSync(recursive: true);
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = _dpr;
    debugDisableShadows = false;

    late AppServices services;
    final shot = GlobalKey();
    final now = DateTime.now();

    await tester.runAsync(() async {
      await _loadFonts();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
      SharedPreferences.setMockInitialValues({});
      final settings = await AppSettings.load();
      final labels = LabelSet.parse(await rootBundle.loadString('assets/model/labels.txt'));
      final policy = PolicyConfig.fromJson(
          jsonDecode(await rootBundle.loadString('assets/model/policy_config.json')) as Map<String, dynamic>);
      final meta = jsonDecode(await rootBundle.loadString('assets/model/model_meta.json')) as Map<String, dynamic>;
      services = AppServices(
        settings: settings,
        labels: labels,
        model: ModelInfo(version: meta['model_version'] as String, policy: policy),
        classifier: Classifier.unloaded(labels.labels.length),
        advice: await AdviceRepository.load(),
        scans: await ScanRepository.open(dbPath: '${tmp.path}/shots.db', photoDir: tmp),
        voice: VoiceReadout.silent(),
      );
    });

    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await tester.pump(const Duration(milliseconds: 400));
      }
      // Decode every visible photo. The decoder hands frames over on a
      // frame callback, so keep drawing frames while real time passes.
      var pending = 0;
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          pending++;
          precacheImage((e.widget as Image).image, e).whenComplete(() => pending--);
        }
      });
      for (var i = 0; i < 100 && pending > 0; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle(
          const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    }

    var n = 0;
    Future<void> save(String name) async {
      await settle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(shot));
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: _dpr);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        n++;
        File('${_out.path}/${n.toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    final scans = services.scans;
    Future<ScanRecord> add(String crop, Outcome outcome, Band band, List<Ranked> top3, Duration ago,
        {String? photo, String? watchFor, int? session}) {
      return tester.runAsync(() => scans.insert(ScanRecord(
            timestamp: now.subtract(ago),
            crop: crop,
            top1Class: top3.first.label,
            top1Prob: top3.first.prob,
            top3: top3,
            band: band,
            outcome: outcome,
            modelVersion: services.model.version,
            watchFor: watchFor,
            photoPath: photo,
            sessionId: session,
          ))).then((r) => r!);
    }

    // ---- sample history ---------------------------------------------
    final rust = await add('maize', Outcome.diagnosis, Band.high,
        const [Ranked('maize_rust', 0.94), Ranked('maize_leaf_blight_or_spot', 0.04), Ranked('maize_healthy', 0.01)],
        const Duration(days: 7, hours: 2),
        photo: _photo('maize_rust', tmp));
    await tester.runAsync(() => scans.addTreatment(Treatment(
          scanId: rust.id!,
          timestamp: now.subtract(const Duration(days: 7)),
          action: TreatmentAction.sprayed,
          product: 'Mancozeb',
          followUpAt: now.subtract(const Duration(hours: 3)),
        )));
    await add('bean', Outcome.confusionPair, Band.medium,
        const [Ranked('bean_rust', 0.52), Ranked('bean_angular_leaf_spot', 0.41), Ranked('bean_healthy', 0.05)],
        const Duration(days: 3),
        photo: _photo('bean_rust', tmp));
    final unsure = await add('tomato', Outcome.unsure, Band.low,
        const [Ranked('tomato_early_blight', 0.46), Ranked('tomato_target_spot', 0.31), Ranked('tomato_healthy', 0.12)],
        const Duration(days: 2),
        photo: _photo('tomato_target_spot', tmp));
    final blight = await add('tomato', Outcome.diagnosis, Band.medium,
        const [Ranked('tomato_late_blight', 0.81), Ranked('tomato_early_blight', 0.11), Ranked('tomato_healthy', 0.04)],
        const Duration(days: 1, hours: 5),
        photo: _photo('tomato_late_blight', tmp));

    // Field check: five maize leaves from different plants.
    final first = await add('maize', Outcome.diagnosis, Band.high,
        const [Ranked('maize_streak_virus', 0.91), Ranked('maize_healthy', 0.05), Ranked('maize_rust', 0.02)],
        const Duration(minutes: 30),
        photo: _photo('maize_streak_virus', tmp));
    final session = (await tester.runAsync(() => scans.startSession(first)))!;
    final leaves = [
      ('maize_streak_virus', 0.88, Band.high, 1),
      ('maize_healthy', 0.97, Band.high, 0),
      ('maize_streak_virus', 0.79, Band.medium, 2),
      ('maize_streak_virus', 0.93, Band.high, 3),
    ];
    for (final (i, (label, p, band, nth)) in leaves.indexed) {
      await add('maize', Outcome.diagnosis, band,
          [Ranked(label, p), Ranked(label == 'maize_healthy' ? 'maize_rust' : 'maize_healthy', (1 - p) * 0.7)],
          Duration(minutes: 28 - i * 2),
          photo: _photo(label, tmp, nth),
          session: session);
    }

    // ---- screens ----------------------------------------------------
    await tester.pumpWidget(RepaintBoundary(key: shot, child: CropShieldApp(services: services)));
    await save('welcome');

    await tester.runAsync(() => services.settings.setOnboarded(true));
    await save('home');

    final nav = Navigator.of(tester.element(find.byType(Shell)));
    Future<void> open(Widget screen, String name) async {
      nav.push(MaterialPageRoute<void>(builder: (_) => screen));
      await save(name);
      nav.pop();
      await tester.pumpAndSettle(
          const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    }

    await open(ResultScreen(record: rust), 'result_maize_rust');
    await open(FieldCheckScreen(sessionId: session), 'field_check');
    await open(ResultScreen(record: unsure), 'result_not_sure');

    await tester.tap(find.byType(NavigationDestination).at(2));
    await save('history');
    await tester.tap(find.byType(NavigationDestination).at(1));
    await save('library');
    await tester.tap(find.byType(NavigationDestination).at(0));
    await tester.pumpAndSettle();

    await tester.runAsync(() => services.settings.setThemeMode(ThemeMode.dark));
    await open(ResultScreen(record: blight), 'result_dark_mode');

    await tester.runAsync(() => services.settings.setLanguage('sn'));
    await tester.runAsync(() => services.settings.setThemeMode(ThemeMode.light));
    await save('home_shona');

    debugDisableShadows = true;
    tester.view.reset();
    // ignore: avoid_print
    print('Saved $n screenshots to ${_out.absolute.path}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
