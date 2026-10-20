import 'dart:io';
import 'dart:typed_data';

import 'package:cropshield/core/preprocess.dart';
import 'package:cropshield/services/image_pipeline.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Float32List _readF32(String path) {
  final bytes = File(path).readAsBytesSync();
  return Float32List.fromList(ByteData.sublistView(bytes).buffer.asFloat32List(
      bytes.offsetInBytes, bytes.lengthInBytes ~/ 4));
}

void _expectClose(Float32List actual, Float32List expected) {
  expect(actual.length, expected.length);
  var worst = 0.0;
  var at = -1;
  for (var i = 0; i < actual.length; i++) {
    final d = (actual[i] - expected[i]).abs();
    if (d > worst) {
      worst = d;
      at = i;
    }
  }
  // Spec section 8: match Python to 3 decimal places.
  expect(worst, lessThan(0.001), reason: 'worst diff $worst at index $at');
}

void main() {
  group('matches tools/cropshield_common.py on the fixture', () {
    final png = img.decodePng(File('test/fixtures/preprocess_input.png').readAsBytesSync())!;
    final rgb = toRgb(png);

    test('fixture decoded as 300x220 RGB', () {
      expect(rgb.width, 300);
      expect(rgb.height, 220);
    });

    test('gallery path (squash whole photo)', () {
      _expectClose(preprocess(rgb).input, _readF32('test/fixtures/preprocess_gallery.f32'));
    });

    test('camera path (0.8 centred square)', () {
      _expectClose(preprocess(rgb, squareFraction: kCameraBoxFraction).input,
          _readF32('test/fixtures/preprocess_camera.f32'));
    });
  });

  test('area downscale averages exact boxes', () {
    // 4x4 single-value-per-pixel ramp, 2x reduction -> means of 2x2 blocks.
    final px = Uint8List(4 * 4 * 3);
    for (var i = 0; i < 16; i++) {
      px.fillRange(i * 3, i * 3 + 3, i);
    }
    final out = areaDownscale(RgbImage(4, 4, px), maxDim: 2);
    expect(out.width, 2);
    expect([for (var i = 0; i < 4; i++) out.data[i * 3]], [2.5, 4.5, 10.5, 12.5]);
  });

  test('images already <= 160 px are not area-resampled', () {
    final px = Uint8List(160 * 100 * 3)..fillRange(0, 160 * 100 * 3, 7);
    final out = areaDownscale(RgbImage(160, 100, px));
    expect(out.width, 160);
    expect(out.height, 100);
  });

  test('bilinear resize to the same size is the identity', () {
    final data = Float64List.fromList([for (var i = 0; i < 4 * 4 * 3; i++) i.toDouble()]);
    final out = bilinearResize(FloatImage(4, 4, data), 4, 4);
    expect(out, Float32List.fromList(data.map((e) => e.toDouble()).toList()));
  });

  test('output is raw 0-255, 128x128x3', () {
    final px = Uint8List(400 * 300 * 3)..fillRange(0, 400 * 300 * 3, 255);
    final out = preprocess(RgbImage(400, 300, px)).input;
    expect(out.length, 128 * 128 * 3);
    expect(out.every((v) => (v - 255).abs() < 1e-3), isTrue);
  });
}
