# CropShield app (Phase 2 MVP)

Offline Flutter app: pick crop, photograph leaf, see an honest result, read
vetted advice, scan saved to history. Built from the spec doc
"CropShield Phase 2 — Android App Build Spec".

## First-time setup

1. Install the Flutter SDK (stable) and Android command-line tools, then
   run `flutter doctor` until the Android toolchain is green.
2. Generate the Android scaffolding (existing files are kept, including
   `android/app/src/main/AndroidManifest.xml`):

   ```
   cd app
   flutter create --org zw.cropshield --project-name cropshield --platforms android .
   flutter pub get
   ```

   Check that `android/app/build.gradle(.kts)` has `minSdk = 24` or
   higher (Android 7.0, the spec target). If `flutter build` asks for a
   higher minSdk because of a plugin, note it in the spec doc.
3. Run the unit tests (no phone needed):

   ```
   flutter test --exclude-tags release
   ```

## Getting the model in (Colab)

```
python tools/export_tflite.py --checkpoint models/23class_128px_fullaug_beanmerge_v1/cropshield_model_final.keras \
    --manifest outputs/23class_128px_fullaug_beanmerge_v1/run_manifest.txt \
    --data "CropShield Data/dataset_classification" --out export
python tools/parity_check.py --export export --data "CropShield Data/dataset_classification"
python tools/calibrate.py   --export export --data "CropShield Data/dataset_classification" --variant <picked>
```

`parity_check.py` prints which variant to ship. Then copy into `app/assets/model/`:

| From `export/` | To `app/assets/model/` |
| --- | --- |
| `cropshield_<variant>.tflite` | `model.tflite` |
| `labels.txt` | `labels.txt` |
| `model_meta.json` | `model_meta.json` |
| `policy_config.json` | `policy_config.json` |

Until then the app stops at start-up with "could not load model.tflite",
by design.

## On-device checks

- Parity: `adb push export/golden /sdcard/Android/data/zw.cropshield.cropshield/files/golden`,
  then About > Golden-set parity check (debug builds only). Needs >= 99% top-1
  agreement; it also reports inference p90 for the latency target.
- Timings for every scan are printed as `[timing]` lines in `flutter logs`.

## Release build

```
flutter test                      # includes the release gate; must pass
flutter build apk --release --split-per-abi
```

Give extension officers `app-armeabi-v7a-release.apk` for older phones and
`app-arm64-v8a-release.apk` for newer ones. Sign with your release key
(keep two offline copies: a lost key means no updates for installed apps).

## Layout

- `lib/core/` pure Dart, unit-tested: preprocessing, labels, decision policy,
  quality check, advice validation, strings. Python twins live in
  `tools/cropshield_common.py`; change both together.
- `lib/services/` TFLite, image decoding, sqflite history, settings.
- `lib/ui/` screens.
- `assets/advice/advice_<lang>.json` advice content (agronomist-reviewed).
- `assets/i18n/<lang>.json` UI strings; missing keys fall back to English.

Not in this MVP: GPS capture (the scan record has `lat`/`lon` columns ready),
cloud sync, accounts, dashboard, an "unknown / not a leaf" class.
