import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';
import 'package:image_picker/image_picker.dart';

import '../core/decision_policy.dart';
import '../core/labels.dart';
import '../core/preprocess.dart';
import '../core/quality_check.dart';
import '../core/scan_record.dart';
import '../services/crash_log.dart';
import 'app.dart';
import 'result_screen.dart';

/// Step 2: photograph one leaf inside the framing box, or import a photo.
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, required this.crop, this.sessionId, this.leafNumber = 1});

  final Crop crop;

  /// Set when this photo is another leaf of a field check.
  final int? sessionId;
  final int leafNumber;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  bool _cameraFailed = false;
  bool _busy = false;
  bool _torch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      c.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      // Medium (~720x480) is plenty: the model sees 128 px, and a small
      // photo keeps decode time low on 2 GB phones.
      final c =
          CameraController(back, ResolutionPreset.medium, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await c.initialize();
      // Auto flash bleaches leaf colour and lesions; the torch button gives
      // steady light instead when it is too dark.
      try {
        await c.setFlashMode(FlashMode.off);
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _cameraFailed = false;
        _torch = false;
      });
    } catch (_) {
      if (mounted) setState(() => _cameraFailed = true);
    }
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    try {
      await c.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } catch (_) {
      // Phones without a flash: the button just does nothing.
    }
  }

  /// Focus and meter on the tapped spot, e.g. the lesion, not the soil.
  Future<void> _focusAt(Offset at, Size size) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final point = Offset(at.dx / size.width, at.dy / size.height);
    try {
      if (c.value.focusPointSupported) await c.setFocusPoint(point);
      if (c.value.exposurePointSupported) await c.setExposurePoint(point);
    } catch (_) {}
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    try {
      final file = await c.takePicture();
      await _process(await file.readAsBytes(), cameraBox: true);
    } catch (e, st) {
      _fail(e, st);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_busy) return;
    final picked =
        await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 95);
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      await _process(await picked.readAsBytes(), cameraBox: false);
    } catch (e, st) {
      _fail(e, st);
    }
  }

  Future<void> _process(Uint8List bytes, {required bool cameraBox}) async {
    final services = Services.of(context);
    final shutter = Stopwatch()..start();
    final result = await services.classifier.run(bytes, cameraBox: cameraBox);
    debugPrint('[timing] preprocess ${result.preprocessMs} ms, '
        'inference ${result.inferenceMs} ms, total ${shutter.elapsedMilliseconds} ms');

    if (!result.image.quality.ok && mounted) {
      final useAnyway = await _askAboutQuality(result.image.quality);
      if (!useAnyway) {
        if (mounted) setState(() => _busy = false);
        return;
      }
    }

    final decision = decide(result.probs, services.labels, widget.crop, services.model.policy);
    final now = DateTime.now();
    final photoPath = await services.scans.savePhoto(result.image.thumbnailJpeg, now);
    final record = await services.scans.insert(ScanRecord(
      timestamp: now,
      crop: widget.crop.name,
      top1Class: decision.top.label,
      top1Prob: decision.top.prob,
      top3: decision.top3,
      band: decision.band,
      outcome: decision.outcome,
      watchFor: decision.watchFor,
      modelVersion: services.model.version,
      photoPath: photoPath,
      sessionId: widget.sessionId,
    ));
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ResultScreen(record: record)));
  }

  Future<bool> _askAboutQuality(QualityReport q) async {
    final s = context.s;
    final answer = await showModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
                s.t(q.notLeaf
                    ? 'quality_not_leaf'
                    : q.tooDark
                        ? 'quality_dark'
                        : 'quality_blurry'),
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(s.t(q.notLeaf ? 'quality_not_leaf_body' : 'capture_tips')),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('retake'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('use_anyway'))),
          ],
        ),
      ),
    );
    return answer ?? false;
  }

  void _fail(Object e, StackTrace st) {
    debugPrint('scan failed: $e');
    CrashLog.instance?.record(e, st, context: 'scan');
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.s.t('scan_failed'))));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = _controller;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sessionId == null
            ? s.t('crop_${widget.crop.name}')
            : s.t('field_capture_title', {'crop': s.t('crop_${widget.crop.name}'), 'n': '${widget.leafNumber}'})),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(s.t('capture_instruction'), textAlign: TextAlign.center),
              ),
              Expanded(
                child: Center(
                  child: c != null && c.value.isInitialized
                      ? CameraPreview(
                          c,
                          child: LayoutBuilder(
                            builder: (context, box) => GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapDown: (d) => _focusAt(d.localPosition, box.biggest),
                              child: const _FramingBox(),
                            ),
                          ),
                        )
                      : _cameraFailed
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(s.t('camera_unavailable'), textAlign: TextAlign.center),
                            )
                          : const CircularProgressIndicator(),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton.filledTonal(
                        tooltip: s.t('gallery'),
                        iconSize: 32,
                        icon: const Icon(IconlyLight.image),
                        onPressed: _busy ? null : _pickFromGallery,
                      ),
                      IconButton.filled(
                        tooltip: s.t('take_photo'),
                        iconSize: 48,
                        icon: const Icon(IconlyBold.camera),
                        onPressed: _busy || c == null ? null : _takePhoto,
                      ),
                      IconButton.filledTonal(
                        tooltip: s.t(_torch ? 'torch_off' : 'torch_on'),
                        isSelected: _torch,
                        iconSize: 32,
                        icon: const Icon(Icons.flashlight_off_outlined),
                        selectedIcon: const Icon(Icons.flashlight_on),
                        onPressed: _busy || c == null ? null : _toggleTorch,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_busy)
            Semantics(
                liveRegion: true,
                label: s.t('analysing'),
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(s.t('analysing'), style: const TextStyle(color: Colors.white)),
                    ]),
                  ),
                )),
        ],
      ),
    );
  }
}

/// Dims everything outside the centred square the model will see. Its size
/// matches kCameraBoxFraction, which the preprocessor crops to.
class _FramingBox extends StatelessWidget {
  const _FramingBox();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _FramingPainter(), size: Size.infinite);
}

class _FramingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * kCameraBoxFraction;
    final box = Rect.fromCenter(center: size.center(Offset.zero), width: side, height: side);
    final rbox = RRect.fromRectAndRadius(box, const Radius.circular(16));
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(rbox)),
      Paint()..color = Colors.black45,
    );
    canvas.drawRRect(
        rbox,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
