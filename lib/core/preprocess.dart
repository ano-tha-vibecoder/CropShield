// Image preprocessing. Must match tools/cropshield_common.py
// reference_preprocess() exactly; test/preprocess_test.dart checks this
// against a fixture that script generates.
//
// Training pipeline being reproduced (confirmed from train_model.py):
//   build_dataset.py: shrink to 160 px long side (Lanczos)
//   image_dataset_from_directory: bilinear resize to 128x128, aspect
//   squashed, no crop, half-pixel centres, no antialias
// The app replaces Lanczos with an exact area average (same job: no
// aliasing on the way down from a large photo), then does the identical
// bilinear step. Output is raw 0-255 float32; the model normalises.

import 'dart:math' as math;
import 'dart:typed_data';

const int kModelInput = 128;
const int kTrainMaxDim = 160;

/// Side of the camera framing box, as a fraction of the shorter image side.
const double kCameraBoxFraction = 0.8;

/// 8-bit RGB, interleaved, row-major.
class RgbImage {
  RgbImage(this.width, this.height, this.pixels)
      : assert(pixels.length == width * height * 3);
  final int width;
  final int height;
  final Uint8List pixels;
}

/// Float RGB, interleaved, row-major.
class FloatImage {
  FloatImage(this.width, this.height, this.data)
      : assert(data.length == width * height * 3);
  final int width;
  final int height;
  final Float64List data;
}

class PreprocessResult {
  PreprocessResult(this.input, this.reduced);

  /// 128*128*3 float32, raw 0-255, ready for the interpreter.
  final Float32List input;

  /// The image after the area step (<= 160 px long side); used by the
  /// quality check.
  final FloatImage reduced;
}

int _roundHalfUp(double x) => (x + 0.5).floor();

RgbImage centerSquare(RgbImage img, double fraction) {
  final side = _roundHalfUp(math.min(img.width, img.height) * fraction);
  final top = (img.height - side) ~/ 2;
  final left = (img.width - side) ~/ 2;
  final out = Uint8List(side * side * 3);
  for (var y = 0; y < side; y++) {
    final src = ((top + y) * img.width + left) * 3;
    out.setRange(y * side * 3, (y + 1) * side * 3, img.pixels, src);
  }
  return RgbImage(side, side, out);
}

FloatImage _toFloat(RgbImage img) {
  final d = Float64List(img.pixels.length);
  for (var i = 0; i < d.length; i++) {
    d[i] = img.pixels[i].toDouble();
  }
  return FloatImage(img.width, img.height, d);
}

/// Exact area-average resample of one axis (downscale only).
FloatImage _areaAxis(FloatImage img, int outLen, {required bool horizontal}) {
  final inLen = horizontal ? img.width : img.height;
  if (outLen == inLen) return img;
  final w = horizontal ? outLen : img.width;
  final h = horizontal ? img.height : outLen;
  final out = Float64List(w * h * 3);
  final scale = inLen / outLen;
  final lines = horizontal ? img.height : img.width;

  for (var o = 0; o < outLen; o++) {
    final start = o * scale;
    final end = start + scale;
    // Precompute the source taps for this output position.
    final taps = <int>[];
    final weights = <double>[];
    var i = start.floor();
    while (i < end && i < inLen) {
      final lo = math.max(start, i.toDouble());
      final hi = math.min(end, (i + 1).toDouble());
      final wt = hi - lo;
      if (wt > 0) {
        taps.add(i);
        weights.add(wt);
      }
      i++;
    }
    for (var line = 0; line < lines; line++) {
      for (var c = 0; c < 3; c++) {
        var acc = 0.0;
        for (var k = 0; k < taps.length; k++) {
          final srcIdx = horizontal
              ? (line * img.width + taps[k]) * 3 + c
              : (taps[k] * img.width + line) * 3 + c;
          acc = acc + img.data[srcIdx] * weights[k];
        }
        final dstIdx = horizontal ? (line * w + o) * 3 + c : (o * w + line) * 3 + c;
        out[dstIdx] = acc / scale;
      }
    }
  }
  return FloatImage(w, h, out);
}

FloatImage areaDownscale(RgbImage img, {int maxDim = kTrainMaxDim}) {
  final f = _toFloat(img);
  final longSide = math.max(img.width, img.height);
  if (longSide <= maxDim) return f;
  final s = maxDim / longSide;
  final nh = math.max(1, _roundHalfUp(img.height * s));
  final nw = math.max(1, _roundHalfUp(img.width * s));
  return _areaAxis(_areaAxis(f, nw, horizontal: true), nh, horizontal: false);
}

class _AxisCoords {
  _AxisCoords(int inLen, int outLen)
      : lo = Int32List(outLen),
        hi = Int32List(outLen),
        frac = Float64List(outLen) {
    final scale = inLen / outLen;
    for (var o = 0; o < outLen; o++) {
      final src = (o + 0.5) * scale - 0.5;
      final fl = src.floorToDouble();
      frac[o] = src - fl;
      lo[o] = fl.toInt().clamp(0, inLen - 1);
      hi[o] = src.ceil().clamp(0, inLen - 1);
    }
  }
  final Int32List lo;
  final Int32List hi;
  final Float64List frac;
}

/// tf.image.resize(method='bilinear', antialias=False) semantics.
Float32List bilinearResize(FloatImage img, int outH, int outW) {
  final ys = _AxisCoords(img.height, outH);
  final xs = _AxisCoords(img.width, outW);
  final out = Float32List(outH * outW * 3);
  final d = img.data;
  final w = img.width;
  for (var y = 0; y < outH; y++) {
    final r0 = ys.lo[y] * w;
    final r1 = ys.hi[y] * w;
    final fy = ys.frac[y];
    for (var x = 0; x < outW; x++) {
      final c0 = xs.lo[x];
      final c1 = xs.hi[x];
      final fx = xs.frac[x];
      for (var c = 0; c < 3; c++) {
        final a = d[(r0 + c0) * 3 + c];
        final b = d[(r0 + c1) * 3 + c];
        final e = d[(r1 + c0) * 3 + c];
        final g = d[(r1 + c1) * 3 + c];
        final top = a * (1 - fx) + b * fx;
        final bot = e * (1 - fx) + g * fx;
        out[(y * outW + x) * 3 + c] = top * (1 - fy) + bot * fy;
      }
    }
  }
  return out;
}

/// Gallery path: [squareFraction] null squashes the whole photo, exactly
/// as training did. Camera path: pass [kCameraBoxFraction] to keep only
/// the framing box.
PreprocessResult preprocess(RgbImage img, {double? squareFraction}) {
  final source = squareFraction == null ? img : centerSquare(img, squareFraction);
  final reduced = areaDownscale(source);
  return PreprocessResult(bilinearResize(reduced, kModelInput, kModelInput), reduced);
}
