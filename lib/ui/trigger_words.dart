import '../data/triggers.dart';

/// The question that all of them answer.
const triggerQuestion = 'What set it off?';

String triggerName(Trigger trigger) => switch (trigger) {
  Trigger.waking => 'After waking',
  Trigger.teaOrCoffee => 'Tea or coffee',
  Trigger.meal => 'After a meal',
  Trigger.stress => 'Stress',
  Trigger.friends => 'Friends',
  Trigger.alcohol => 'Alcohol',
  Trigger.boredom => 'Boredom',
  Trigger.travel => 'Travel',
  Trigger.other => 'Other',
};

const triggerWeeks = triggerDays ~/ 7;

/// "Most often tea or coffee, then stress". Doesn't count towards enough
/// answers, because that would be counting towards cigarettes.
String triggerLine(TriggerLog log) {
  final common = [for (final t in log.common) triggerName(t).toLowerCase()];
  return switch (log.answered) {
    0 => 'Add a reason after you log a cigarette',
    < enoughAnswers => 'Too few reasons yet to see a pattern',
    _ when common.isEmpty =>
      'Nothing stands out in the last $triggerWeeks weeks',
    _ => 'Most often ${common.join(', then ')}',
  };
}

/// The words after "You smoked", with nothing for [Trigger.other].
String smokedWhen(Trigger trigger) => switch (trigger) {
  Trigger.waking => 'after waking',
  Trigger.teaOrCoffee => 'with tea or coffee',
  Trigger.meal => 'after a meal',
  Trigger.stress => 'out of stress',
  Trigger.friends => 'with friends',
  Trigger.alcohol => 'with alcohol',
  Trigger.boredom => 'out of boredom',
  Trigger.travel => 'on the way somewhere',
  Trigger.other => throw ArgumentError('It has no words of its own'),
};

/// The step of doing without one there, and what to tick once it is done.
({String step, String done}) withoutWords(Trigger trigger) => switch (trigger) {
  Trigger.teaOrCoffee => (
    step: 'One tea or coffee without a cigarette',
    done: 'I had a tea or coffee without a cigarette today',
  ),
  Trigger.meal => (
    step: 'One meal without a cigarette after it',
    done: 'I had a meal without a cigarette after it today',
  ),
  Trigger.stress => (
    step: 'One stressful moment without a cigarette',
    done: 'I got through a stressful moment without a cigarette today',
  ),
  Trigger.friends => (
    step: 'Say no to one cigarette with friends',
    done: 'I said no to a cigarette with friends today',
  ),
  Trigger.boredom => (
    step: 'One dull moment without a cigarette',
    done: 'I got through a dull moment without a cigarette today',
  ),
  Trigger.travel => (
    step: 'One trip without a cigarette',
    done: 'I made a trip without a cigarette today',
  ),
  Trigger.waking ||
  Trigger.alcohol ||
  Trigger.other => throw ArgumentError('No step is about this'),
};

/// The words after "If I", and what to do then: the words after "then I".
/// Most are from docs/research/quit-plan.md#if-then-plans, the others are ours.
({String moment, List<String> ideas}) ifThenWords(Trigger trigger) =>
    switch (trigger) {
      Trigger.waking => (
        moment: 'wake up and want one',
        ideas: [
          'drink water and shower before I touch my phone',
          'have breakfast first',
        ],
      ),
      Trigger.teaOrCoffee => (
        moment: 'have my tea or coffee',
        ideas: [
          'drink it in a different place, standing up',
          'hold the cup in the hand I smoke with',
        ],
      ),
      Trigger.meal => (
        moment: 'finish a meal',
        ideas: [
          'get up at once and brush my teeth',
          'wash the dishes straight away',
        ],
      ),
      Trigger.stress => (
        moment: 'get stressed',
        ideas: ['take the stairs for 3 minutes', 'breathe slowly 10 times'],
      ),
      Trigger.friends => (
        moment: 'am offered one by a friend',
        ideas: [
          'say “No thanks, not this time”',
          'stay inside while they smoke',
        ],
      ),
      Trigger.alcohol => (
        moment: 'go out for drinks',
        ideas: [
          'have something without alcohol',
          'tell one friend beforehand that I want to do without',
        ],
      ),
      Trigger.boredom => (
        moment: 'am bored',
        ideas: ['call or text someone', 'keep my hands busy with something'],
      ),
      Trigger.travel => (
        moment: 'am on the way somewhere',
        ideas: [
          'put my cigarettes where I can’t reach them',
          'chew sugar-free gum',
        ],
      ),
      Trigger.other => throw ArgumentError('No plan is about this'),
    };
