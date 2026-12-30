import 'package:lung_model/lung_model.dart';

import '../data/lung_facts.dart';
import '../lung3d/lung_3d.dart';

/// What the 3D lung can be shown breathing. All but [own] are examples of what
/// happens to a lung, not a forecast for this one.
enum AirExample {
  own('My lung'),
  clean('Clean air', air: LungAir.clean, health: 100, mood: Mood.happy),
  dirty('Dirty air', air: LungAir.dirty, health: 52, mood: Mood.uneasy),
  smoke('Smoke', air: LungAir.smoke, health: 18, mood: Mood.sad),
  quit('After quitting', air: LungAir.clean, health: 74, mood: Mood.content);

  const AirExample(this.title, {this.air, this.health, this.mood});
  final String title;
  final LungAir? air;
  final double? health;
  final Mood? mood;

  String get words => switch (this) {
    own => '',
    clean =>
      'Air goes down to hundreds of millions of air sacs, where oxygen slips '
          'into the blood. On the way, tiny hairs sweep dust back up and out.',
    dirty =>
      'Coarse dust gets stuck in the nose and throat. Fine particles, PM2.5, '
          'reach the air sacs, and the finest pass into the blood. The airways '
          'get sore and swollen. Over years, the risk of heart disease, COPD '
          'and lung cancer goes up.',
    smoke =>
      'Smoke slows the tiny hairs that keep the airways clean, so mucus and '
          'tar stay. Carbon monoxide takes oxygen’s place in the blood. Over '
          'years, air sacs break down for good, and the risk of COPD, lung '
          'cancer, heart attack and stroke goes up.',
    quit =>
      'Within days, carbon monoxide leaves the blood. Within months, most '
          'people cough less and breathe more easily. After ten years, the risk '
          'of lung cancer is about half that of someone who still smokes. '
          'Broken air sacs do not grow back, so sooner is better.',
  };

  Set<FactTopic> get topics => switch (this) {
    own => FactTopic.values.toSet(),
    clean => const {FactTopic.care, FactTopic.body, FactTopic.extremes},
    dirty => const {FactTopic.air},
    smoke => const {FactTopic.smoke},
    quit => const {FactTopic.quit},
  };
}
