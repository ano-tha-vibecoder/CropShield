import 'dart:math';

import 'package:cropshield/ui/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2 contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) => v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final (hi, lo) = (max(lum(a), lum(b)), min(lum(a), lum(b)));
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, t) in [('light', Tones.light), ('dark', Tones.dark)]) {
    test('$name outcome colours are readable (WCAG AA, 4.5:1)', () {
      for (final (what, pair) in [
        ('healthy', t.healthy),
        ('watch', t.watch),
        ('disease', t.disease),
        ('unsure', t.unsure),
      ]) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: what);
        // Band pill on the result card: band text on the card colour.
        expect(contrast(t.card, pair.$2), greaterThanOrEqualTo(4.5), reason: '$what on card');
      }
    });
  }

  test('both themes carry the tones', () {
    expect(buildTheme().extension<Tones>(), Tones.light);
    expect(buildTheme(Brightness.dark).extension<Tones>(), Tones.dark);
  });
}
