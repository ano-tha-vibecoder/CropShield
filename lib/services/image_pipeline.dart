// Decode a photo and turn it into model input. Runs inside a background
// isolate (see classifier.dart), never on the UI thread.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../core/preprocess.dart';
import '../core/quality_check.dart';

class ImageDecodeError implements Exception {
  @override
  String toString() => 'ImageDecodeError: could not read this photo';
}

class PreparedImage {
  PreparedImage(this.input, this.quality, this.thumbnailJpeg);

  final Float32List input;
  final QualityReport quality;

  /// What gets stored in history: the region the model saw, 512 px long side.
  final Uint8List thumbnailJpeg;
}

/// Any decoded image -> 8-bit RGB (alpha dropped, palette expanded).
RgbImage toRgb(img.Image image) {
  final c = image.convert(format: img.Format.uint8, numChannels: 3);
  final bytes = c.getBytes(order: img.ChannelOrder.rgb);
  return RgbImage(c.width, c.height, Uint8List.fromList(bytes));
}

PreparedImage prepareImageSync(Uint8List bytes, {required bool cameraBox}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw ImageDecodeError();
  final oriented = img.bakeOrientation(decoded);
  final rgb = toRgb(oriented);

  final result = preprocess(rgb, squareFraction: cameraBox ? kCameraBoxFraction : null);
  final quality = checkQuality(result.reduced);

  var region = oriented;
  if (cameraBox) {
    final side = (math.min(rgb.width, rgb.height) * kCameraBoxFraction + 0.5).floor();
    region = img.copyCrop(oriented,
        x: (rgb.width - side) ~/ 2, y: (rgb.height - side) ~/ 2, width: side, height: side);
  }
  const maxSide = 512;
  if (math.max(region.width, region.height) > maxSide) {
    region = region.width >= region.height
        ? img.copyResize(region, width: maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(region, height: maxSide, interpolation: img.Interpolation.average);
  }
  final thumb = img.encodeJpg(region, quality: 85);
  return PreparedImage(result.input, quality, thumb);
}
