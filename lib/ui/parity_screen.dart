// Debug-only on-device parity check (spec section 8).
//
// 1. python tools/parity_check.py  -> export/golden/ (images + golden_expected.csv)
// 2. adb push export/golden /sdcard/Android/data/zw.cropshield.cropshield/files/golden
// 3. About -> Golden-set parity check -> Run
// Target: >= 99% top-1 agreement with Python TFLite. Also logs latency p90.
// Writes golden_device.csv next to the images; Share sends it off the phone.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:iconly_plus/iconly_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'app.dart';

class ParityScreen extends StatefulWidget {
  const ParityScreen({super.key});

  @override
  State<ParityScreen> createState() => _ParityScreenState();
}

class _ParityScreenState extends State<ParityScreen> {
  String _variant = 'fp32';
  String _status = 'Pick the variant bundled as model.tflite, then Run.';
  bool _running = false;
  String? _csvPath;

  Future<void> _run() async {
    final services = Services.of(context);
    setState(() {
      _running = true;
      _csvPath = null;
    });
    try {
      final base = await getExternalStorageDirectory();
      final dir = Directory(p.join(base!.path, 'golden'));
      final expectedFile = File(p.join(dir.path, 'golden_expected.csv'));
      if (!expectedFile.existsSync()) {
        setState(() => _status = 'Missing ${expectedFile.path}. Push the golden set with adb first.');
        return;
      }
      final lines = expectedFile.readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
      final header = lines.first.split(',');
      final topCol = header.indexOf('${_variant}_top1');
      final pCol = header.indexOf('${_variant}_p');
      final out = StringBuffer('file,true_label,expected_top1,device_top1,expected_p,device_p,preprocess_ms,inference_ms\n');
      var agree = 0, n = 0;
      var maxGap = 0.0;
      final inferMs = <int>[], totalMs = <int>[];

      for (final line in lines.skip(1)) {
        final cols = line.split(',');
        final bytes = await File(p.join(dir.path, cols[0])).readAsBytes();
        final sw = Stopwatch()..start();
        final r = await services.classifier.run(bytes, cameraBox: false);
        totalMs.add(sw.elapsedMilliseconds);
        inferMs.add(r.inferenceMs);
        var best = 0;
        for (var i = 1; i < r.probs.length; i++) {
          if (r.probs[i] > r.probs[best]) best = i;
        }
        final top = services.labels.labels[best];
        final expP = double.parse(cols[pCol]);
        n++;
        if (top == cols[topCol]) {
          agree++;
          maxGap = (r.probs[best] - expP).abs() > maxGap ? (r.probs[best] - expP).abs() : maxGap;
        }
        out.writeln('${cols[0]},${cols[1]},${cols[topCol]},$top,$expP,'
            '${r.probs[best].toStringAsFixed(5)},${r.preprocessMs},${r.inferenceMs}');
        if (n % 10 == 0) setState(() => _status = 'Running... $n/${lines.length - 1}');
      }

      int p90(List<int> xs) => (xs..sort())[((xs.length - 1) * 0.9).round()];
      final csv = File(p.join(dir.path, 'golden_device.csv'))..writeAsStringSync(out.toString());
      final rate = agree / n;
      setState(() {
        _csvPath = csv.path;
        _status = 'Variant $_variant, $n images\n'
            'Top-1 agreement: ${(rate * 100).toStringAsFixed(2)}% '
            '(${rate >= 0.99 ? 'PASS' : 'FAIL'}, need >= 99%)\n'
            'Max prob gap where top-1 agrees: ${maxGap.toStringAsFixed(4)}\n'
            'Inference p90: ${p90(inferMs)} ms (target < 800)\n'
            'Decode+preprocess+inference p90: ${p90(totalMs)} ms\n'
            'Model: ${services.model.version}';
      });
    } catch (e) {
      setState(() => _status = 'Failed: $e');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Golden-set parity')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'fp32', label: Text('FP32')),
              ButtonSegment(value: 'fp16', label: Text('FP16')),
              ButtonSegment(value: 'int8', label: Text('INT8')),
            ],
            selected: {_variant},
            onSelectionChanged: _running ? null : (v) => setState(() => _variant = v.first),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _running ? null : _run, child: const Text('Run')),
          const SizedBox(height: 16),
          Text(_status),
          if (_csvPath != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(IconlyLight.send),
              label: const Text('Share golden_device.csv'),
              onPressed: () => Share.shareXFiles([XFile(_csvPath!)]),
            ),
          ],
        ],
      ),
    );
  }
}
