// Class labels and crop helpers. Pure Dart: no Flutter imports in lib/core/.

enum Crop { bean, maize, pepperbell, potato, tomato }

Crop cropOf(String label) => Crop.values.byName(label.split('_').first);

bool isHealthy(String label) => label.endsWith('_healthy');

const Set<String> viralClasses = {
  'maize_lethal_necrosis',
  'maize_streak_virus',
  'tomato_yellow_leaf_curl_virus',
  'tomato_mosaic_virus',
};

/// Pairs the model is known to confuse (spec section 4, rule 5).
const List<Set<String>> confusionPairs = [
  {'bean_rust', 'bean_angular_leaf_spot'},
];

class LabelMismatch implements Exception {
  LabelMismatch(this.message);
  final String message;
  @override
  String toString() => 'LabelMismatch: $message';
}

/// labels.txt, one class per line, in the model's output order.
class LabelSet {
  LabelSet(this.labels) {
    if (labels.isEmpty) throw LabelMismatch('labels.txt is empty');
    for (final l in labels) {
      try {
        cropOf(l);
      } on ArgumentError {
        throw LabelMismatch('unknown crop prefix in label "$l"');
      }
    }
    if (labels.toSet().length != labels.length) {
      throw LabelMismatch('duplicate labels');
    }
  }

  factory LabelSet.parse(String text) => LabelSet(text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList(growable: false));

  final List<String> labels;

  int get length => labels.length;

  List<int> indicesFor(Crop crop) => [
        for (var i = 0; i < labels.length; i++)
          if (cropOf(labels[i]) == crop) i
      ];

  /// Spec section 3, rule 4: refuse to run if the model and labels disagree.
  void checkOutputLength(int outputLength) {
    if (outputLength != labels.length) {
      throw LabelMismatch(
          'model outputs $outputLength classes but labels.txt has ${labels.length}');
    }
  }
}
