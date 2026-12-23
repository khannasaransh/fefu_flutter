import 'package:airapp_flutter/ui/words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('time lost reads as months below a year, and as years above', () {
    expect(
      [
        for (final y in [0.0, 0.03, 0.08, 0.7, 0.97, 1.04, 3.68, 9.96, 17.9])
          timeSpan(y),
      ],
      [
        '0 years',
        '0 years',
        '1 month',
        '8 months',
        '1 year',
        '1 year',
        '3.7 years',
        '10 years',
        '18 years',
      ],
    );
  });

  test('rounded years are the ones that are shown', () {
    for (var y = 0.0; y < 20; y += 0.013) {
      expect(timeSpan(roundedYears(y)), timeSpan(y), reason: '$y');
    }
  });
}
