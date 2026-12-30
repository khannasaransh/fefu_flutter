import 'dart:math';

import '../lung3d/parts.dart';
import 'lung_fact_list.dart';

export 'lung_fact_list.dart';

enum FactTopic {
  body('Your lungs'),
  animals('Animals'),
  history('History'),
  extremes('Extremes'),
  care('Good air'),
  smoke('Smoke'),
  air('Dirty air'),
  quit('Quitting');

  const FactTopic(this.title);
  final String title;
}

/// One thing worth knowing about lungs, the air or smoking, and who says so.
class LungFact {
  const LungFact(
    this.text,
    this.source, {
    this.topic = FactTopic.body,
    this.parts = const [],
    this.heavy = false,
  });
  final String text;
  final String source;
  final FactTopic topic;

  /// The parts of the lung that it is about.
  final List<LungPart> parts;

  /// About illness, death or surgery: not for someone who only opened the app.
  final bool heavy;
}

/// Shuffled once, the same way for everyone, so that topics take turns and no
/// fact comes back before all the others have been shown.
List<LungFact> _shuffled(Iterable<LungFact> facts) =>
    facts.toList()..shuffle(Random(4));

/// Short enough for Home, and nothing about death or serious illness. Those on
/// air and smoking are spread evenly between those on lungs.
List<LungFact> _forHome({required bool smokes}) {
  final light = lungFacts.where((f) => !f.heavy && f.text.length <= 95);
  bool isOnAir(LungFact f) => switch (f.topic) {
    FactTopic.air || FactTopic.smoke || FactTopic.quit => true,
    _ => false,
  };
  final onLungs = _shuffled(light.where((f) => !isOnAir(f)));
  final onAir = _shuffled(
    light.where((f) => isOnAir(f) && (smokes || f.topic != FactTopic.quit)),
  );
  final all = <LungFact>[];
  var next = 0;
  for (final (i, fact) in onLungs.indexed) {
    all.add(fact);
    while (next < onAir.length * (i + 1) ~/ onLungs.length) {
      all.add(onAir[next++]);
    }
  }
  return all;
}

final _light = _forHome(smokes: false);
final _lightForSmokers = _forHome(smokes: true);

/// The light-hearted fact for Home on [day], or the one [further] on. What
/// quitting does is only news to someone who smokes.
LungFact homeFact(int day, {required bool smokes, int further = 0}) {
  final facts = smokes ? _lightForSmokers : _light;
  return facts[(day + further) % facts.length];
}

/// Every fact about [part], in a fixed mixed order.
List<LungFact> factsAbout(LungPart part) =>
    _shuffled(lungFacts.where((f) => f.parts.contains(part)));

/// Every fact on one of [topics], in a fixed mixed order.
List<LungFact> factsOn(Set<FactTopic> topics) =>
    _shuffled(lungFacts.where((f) => topics.contains(f.topic)));
