import 'dart:typed_data';

import 'package:cropshield/core/preprocess.dart';
import 'package:cropshield/core/quality_check.dart';
import 'package:flutter_test/flutter_test.dart';

/// 64x64 image of [rgb] with a checkerboard of +/-[contrast] so it is sharp.
FloatImage solid(List<double> rgb, {double contrast = 40}) {
  const n = 64;
  final d = Float64List(n * n * 3);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final delta = (x + y).isEven ? contrast : -contrast;
      for (var c = 0; c < 3; c++) {
        d[(y * n + x) * 3 + c] = (rgb[c] + delta).clamp(0, 255).toDouble();
      }
    }
  }
  return FloatImage(n, n, d);
}

void main() {
  test('a green leaf passes', () {
    final q = checkQuality(solid([70, 140, 60]));
    expect(q.notLeaf, isFalse);
    expect(q.ok, isTrue);
  });

  test('a mostly brown leaf with some green passes', () {
    final img = solid([140, 100, 50]);
    // 5% of pixels green, like a necrotic leaf with a living margin.
    final greenPixels = (img.width * img.height * 0.05).round();
    for (var i = 0; i < greenPixels; i++) {
      img.data[i * 3] = 60;
      img.data[i * 3 + 1] = 130;
      img.data[i * 3 + 2] = 50;
    }
    expect(checkQuality(img).notLeaf, isFalse);
  });

  test('skin, grey and blue photos are not leaves', () {
    for (final rgb in [
      [200.0, 150.0, 120.0],
      [128.0, 128.0, 128.0],
      [90.0, 140.0, 220.0],
    ]) {
      final q = checkQuality(solid(rgb, contrast: 0));
      expect(q.notLeaf, isTrue, reason: '$rgb');
      expect(q.ok, isFalse);
    }
  });

  test('dark and flat photos are flagged', () {
    expect(checkQuality(solid([10, 20, 10], contrast: 5)).tooDark, isTrue);
    expect(checkQuality(solid([70, 140, 60], contrast: 0)).tooBlurry, isTrue);
  });

  test('leaf fraction is a share of pixels', () {
    expect(checkQuality(solid([70, 140, 60])).leafFraction, 1.0);
    expect(checkQuality(solid([128, 128, 128])).leafFraction, 0.0);
  });
}
