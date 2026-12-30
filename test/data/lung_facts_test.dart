import 'dart:io';

import 'package:airapp_flutter/data/lung_facts.dart';
import 'package:airapp_flutter/lung3d/parts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('there are 500 different facts, each with a source', () {
    expect(lungFacts, hasLength(500));
    expect({for (final f in lungFacts) f.text.toLowerCase()}, hasLength(500));
    for (final f in lungFacts) {
      expect(f.source, isNotEmpty, reason: f.text);
      expect(f.text, matches(RegExp(r'[.!?”]$')));
      expect(f.text.length, lessThanOrEqualTo(120), reason: f.text);
    }
  });

  test('the research note lists every fact with a link', () {
    final lines = File('docs/research/lung-facts.md').readAsLinesSync();
    for (final f in lungFacts) {
      final line = lines.where((l) => l.startsWith('- ${f.text} ['));
      expect(line, hasLength(1), reason: f.text);
      expect(line.single, contains('](https://'), reason: f.text);
    }
  });

  test('every part and every topic has some of its own', () {
    for (final part in LungPart.values) {
      expect(
        factsAbout(part).length,
        greaterThanOrEqualTo(4),
        reason: part.name,
      );
    }
    for (final topic in FactTopic.values) {
      expect(factsOn({topic}).length, greaterThan(10), reason: topic.name);
    }
  });

  test('Home shows only light facts, and all of them before one returns', () {
    for (final smokes in [true, false]) {
      final first = homeFact(20000, smokes: smokes);
      final seen = [first];
      for (var day = 20001; ; day++) {
        final f = homeFact(day, smokes: smokes);
        if (f == first) break;
        seen.add(f);
      }
      expect(seen.toSet(), hasLength(seen.length));
      expect(seen.length, greaterThan(200));
      for (final f in seen) {
        expect(f.heavy, isFalse, reason: f.text);
        expect(
          f.text,
          isNot(
            matches(
              RegExp(r'cancer|death|\bdie[sd]?\b|COPD', caseSensitive: false),
            ),
          ),
        );
      }
      expect(seen.any((f) => f.topic == FactTopic.quit), smokes);
      // Air and smoking come up at least once a week.
      for (var i = 0; i + 7 <= seen.length; i++) {
        expect(
          seen.sublist(i, i + 7).map((f) => f.topic),
          anyElement(isIn([FactTopic.air, FactTopic.smoke, FactTopic.quit])),
        );
      }
    }
  });

  test('a tap on Home brings the fact of the day after', () {
    expect(
      homeFact(100, smokes: false, further: 1),
      homeFact(101, smokes: false),
    );
  });
}
