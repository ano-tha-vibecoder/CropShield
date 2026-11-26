// TFLite wrapper. The interpreter is created once and reused (spec
// section 5); each scan does decode + preprocess + inference in one
// background isolate that borrows the interpreter by address.

import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../core/labels.dart';
import '../core/preprocess.dart';
import 'image_pipeline.dart';

const kModelAsset = 'assets/model/model.tflite';

class ModelError implements Exception {
  ModelError(this.message);
  final String message;
  @override
  String toString() => 'ModelError: $message';
}

class InferenceResult {
  InferenceResult(this.image, this.probs, this.preprocessMs, this.inferenceMs);
  final PreparedImage image;
  final List<double> probs;
  final int preprocessMs;
  final int inferenceMs;
}

class Classifier {
  Classifier._(this._interpreter, this.outputLength);

  /// No model loaded: for rendering screens in tests, never for scanning.
  @visibleForTesting
  Classifier.unloaded(this.outputLength) : _interpreter = null;

  final Interpreter? _interpreter;
  final int outputLength;

  static Future<Classifier> load(LabelSet labels) async {
    final Interpreter interpreter;
    try {
      interpreter = await Interpreter.fromAsset(kModelAsset, options: InterpreterOptions()..threads = 2);
    } catch (e) {
      throw ModelError('could not load $kModelAsset ($e). Copy the exported model there.');
    }
    interpreter.allocateTensors();
    final inShape = interpreter.getInputTensor(0).shape;
    if (inShape.length != 4 || inShape[1] != kModelInput || inShape[2] != kModelInput || inShape[3] != 3) {
      interpreter.close();
      throw ModelError('model input is $inShape, expected [1, $kModelInput, $kModelInput, 3]');
    }
    final outLen = interpreter.getOutputTensor(0).shape.last;
    try {
      labels.checkOutputLength(outLen);
    } on LabelMismatch catch (e) {
      interpreter.close();
      throw ModelError(e.message);
    }
    return Classifier._(interpreter, outLen);
  }

  Future<InferenceResult> run(Uint8List photoBytes, {required bool cameraBox}) {
    final address = _interpreter!.address;
    final n = outputLength;
    return Isolate.run(() {
      final sw = Stopwatch()..start();
      final prepared = prepareImageSync(photoBytes, cameraBox: cameraBox);
      final pre = sw.elapsedMilliseconds;
      sw.reset();
      final probs = _infer(address, prepared.input, n);
      return InferenceResult(prepared, probs, pre, sw.elapsedMilliseconds);
    });
  }

  /// Runs an already-preprocessed input (used by tests and the parity screen).
  Future<List<double>> runInput(Float32List input) {
    final address = _interpreter!.address;
    final n = outputLength;
    return Isolate.run(() => _infer(address, input, n));
  }

  void close() => _interpreter?.close();
}

List<double> _infer(int address, Float32List input, int n) {
  final interpreter = Interpreter.fromAddress(address, allocated: true);
  final output = [List<double>.filled(n, 0)];
  interpreter.run(input.reshape([1, kModelInput, kModelInput, 3]), output);
  return List<double>.from(output[0]);
}
