// Photo quality check (spec section 2, Should Have): reject photos that
// are too dark or too blurred before inference. Thresholds are
// provisional; tune them on the field photos collected in weeks 8-9.

import 'preprocess.dart';

class QualityThresholds {
  const QualityThresholds({this.minMeanLuma = 35, this.minSharpness = 40});

  /// Mean luma (0-255) below this is "too dark".
  final double minMeanLuma;

  /// Variance of the Laplacian below this is "too blurry".
  final double minSharpness;
}

class QualityReport {
  const QualityReport({required this.meanLuma, required this.sharpness, required this.thresholds});

  final double meanLuma;
  final double sharpness;
  final QualityThresholds thresholds;

  bool get tooDark => meanLuma < thresholds.minMeanLuma;
  bool get tooBlurry => sharpness < thresholds.minSharpness;
  bool get ok => !tooDark && !tooBlurry;
}

/// Runs on the area-reduced image (<= 160 px), so the cost is fixed and
/// sharpness is measured at the scale the model sees.
QualityReport checkQuality(FloatImage img,
    {QualityThresholds thresholds = const QualityThresholds()}) {
  final w = img.width, h = img.height;
  final luma = List<double>.filled(w * h, 0);
  var sum = 0.0;
  for (var i = 0; i < w * h; i++) {
    final y = 0.299 * img.data[i * 3] + 0.587 * img.data[i * 3 + 1] + 0.114 * img.data[i * 3 + 2];
    luma[i] = y;
    sum += y;
  }
  final mean = sum / (w * h);

  var n = 0;
  var lapSum = 0.0, lapSq = 0.0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final c = y * w + x;
      final lap = luma[c - 1] + luma[c + 1] + luma[c - w] + luma[c + w] - 4 * luma[c];
      lapSum += lap;
      lapSq += lap * lap;
      n++;
    }
  }
  final variance = n == 0 ? 0.0 : lapSq / n - (lapSum / n) * (lapSum / n);
  return QualityReport(meanLuma: mean, sharpness: variance, thresholds: thresholds);
}
