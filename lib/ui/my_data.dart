import 'dart:convert';
import 'dart:typed_data';

import 'package:lung_model/lung_model.dart';

import '../data/app_store.dart';
import '../data/database.dart';
import 'breathe_screen.dart';
import 'goal_card.dart';
import 'looks_screen.dart';
import 'lung_shop_parts.dart';
import 'memorial_screen.dart';
import 'trigger_words.dart';
import 'week_card.dart';
import 'words.dart';

/// Everything the app holds about the user, as one file that any spreadsheet
/// opens (ADR-0042). Each record is a line: first in plain words, then exactly
/// as it is stored, so that nothing is left out, also of a kind that has no
/// words here.
({String name, Uint8List bytes}) myDataFile(
  List<RecordRow> records, {
  required String? account,
  GoogleAccount? google,
  required DateTime now,
}) {
  final names = <String, String>{}, smoked = <String, String>{};
  final lines = [
    [
      'Date',
      'Time',
      'What',
      'Details',
      'Time (UTC)',
      'Record id',
      'Kind',
      'Stored data',
    ],
    [
      '',
      '',
      'About this file',
      'Numbers about health are estimates, not medical advice',
      '',
      '',
      '',
      '',
    ],
    if (account != null)
      [
        '',
        '',
        google == null ? 'Hidden account' : 'Account',
        account,
        '',
        '',
        '',
        '',
      ],
    if (google != null)
      [
        '',
        '',
        'Google account',
        [?google.name, ?google.email].join(', '),
        '',
        '',
        '',
        jsonEncode(google.stored),
      ],
  ];
  for (final r in records) {
    final at = DateTime.fromMillisecondsSinceEpoch(r.at);
    final data = jsonDecode(r.payload) as Map<String, dynamic>;
    if (r.kind == 'born') names[r.id] = data['name'] as String;
    if (r.kind == 'smoke') {
      smoked[r.id] = '${longDate(r.day)}, ${clockTime(at, clock24: true)}';
    }
    final (what, details) = _inWords(r, data, names, smoked);
    lines.add([
      // The day it counts for, which can be another one after a flight.
      _isoDate(dayStart(r.day)),
      clockTime(at, clock24: true),
      what,
      details,
      at.toUtc().toIso8601String(),
      r.id,
      r.kind,
      r.payload,
    ]);
  }
  return (
    name: 'fefu-data-${_isoDate(now)}.csv',
    bytes: utf8.encode(
      // Tells Excel that it is UTF-8.
      '\uFEFF${[for (final l in lines) '${l.map(_cell).join(',')}\r\n'].join()}',
    ),
  );
}

String _isoDate(DateTime d) => d.toIso8601String().substring(0, 10);

String _cell(String text) => text.contains(RegExp('[",\r\n]'))
    ? '"${text.replaceAll('"', '""')}"'
    : text;

/// Quoted, because a spreadsheet takes a name like "=1+1" for a sum.
String _name(Object? name) => '“$name”';

String _onOff(Object? on) => on == true ? 'on' : 'off';
String _yesNo(Object? yes) => yes == true ? 'yes' : 'no';

/// What a record is about and what it says. [names] are those of the lungs so
/// far, by the id of their first record, and [smoked] when each cigarette was.
(String, String) _inWords(
  RecordRow r,
  Map<String, dynamic> p,
  Map<String, String> names,
  Map<String, String> smoked,
) {
  String number(String key) => count((p[key] as num).toDouble());
  String date(String key) => longDate(p[key] as int);
  switch (r.kind) {
    case 'profile':
      return ('About you', 'Age ${p['age']}');
    case 'habits':
      return (
        'Habits',
        [
          if (p['baseline'] != null)
            'Cigarettes on a typical day: ${number('baseline')}',
          if (p['hoursOutside'] != null)
            'Hours outside a day: ${number('hoursOutside')}',
          if (p['purifier'] != null)
            'Air purifier at home: ${_yesNo(p['purifier'])}',
        ].join('. '),
      );
    case 'place':
      final place = Place.fromJson(p);
      return (
        'Location',
        '${place.label} (${place.lat}, ${place.lon})'
            '${place.manual ? ', picked by hand' : ''}',
      );
    case 'phone':
      return ('Primary phone', 'The lung follows the location of this one');
    case 'prefs':
      return ('Settings', _prefs(p));
    case 'born':
      return (
        'New lung',
        '${_name(p['name'])}, starting at age ${number('startAge')}',
      );
    case 'noLung':
      return ('No new lung for now', '');
    case 'purchase':
      final paid = Purchase.fromJson(p);
      return (
        'Purchase',
        paid == null
            ? ''
            : [
                switch (paid.item) {
                  _ when paid.isGift => 'A lung as a gift',
                  LungItem.first => 'First lung',
                  LungItem.second => 'Second lung',
                  LungItem.third => 'Third lung',
                  LungItem.fourth => 'Fourth lung',
                  _ => 'A later lung',
                },
                '${paid.isGift ? 'Used' : 'Paid'} on '
                    '${longDate(dayOf(paid.boughtAt))}',
                if (paid.code case final code?)
                  'Your own code, which brings it back: ${codeInGroups(code)}',
                switch (paid.state) {
                  PurchaseState.active => null,
                  PurchaseState.refunded => 'Given back by the store',
                  PurchaseState.moved => 'Used in another account now',
                },
                if (paid.replaced) 'Its free replacement was used',
                if (paid.spent) 'Its lung has died',
              ].nonNulls.join('. '),
      );
    case 'gift':
      final gift = GivenGift.fromJson(p);
      return (
        'A gift from you',
        gift == null
            ? ''
            : [
                'Paid on ${longDate(dayOf(gift.boughtAt))}',
                'Code: ${codeInGroups(gift.code)}',
                giftStateWords(gift.state),
              ].join('. '),
      );
    case 'died':
      final cause = DeathCause.values.asNameMap()[p['cause']];
      return (
        'A lung died',
        [
          '${_name(names[p['lungId']])}, at age ${number('age')}, '
              'on ${date('day')}',
          if (cause != null) causeOf(cause),
          'On average ${cigarettes((p['averageDose'] as num).toDouble())} '
              'a day',
        ].join('. '),
      );
    case 'smoke':
      return ('Cigarette', '1 logged');
    case 'trigger':
      final cigarette = smoked[p['cigarette']];
      return (
        'What set it off',
        '${_triggerName(p) ?? 'Removed'}'
            '${cigarette == null ? '' : ', for the cigarette of $cigarette'}',
      );
    case 'ifThen':
      return (
        'If-then plan',
        '${_triggerName(p)}: '
            '${p['then'] == null ? 'removed' : 'then I ${p['then']}'}',
      );
    case 'without':
      return (
        'Once without a cigarette',
        '${_triggerName(p)}: ${_yesNo(p['done'])}, that day',
      );
    case 'total':
      return (
        'Cigarettes that day',
        switch (p['count']) {
          null => 'Back to none logged',
          0 => '0, smoke-free',
          final n => '$n',
        },
      );
    case 'n95':
      return (
        'N95',
        '${p['worn'] == true ? 'Worn outside' : 'Not worn'} that day',
      );
    case 'plan':
      return ('Plan', _plan(p, r.day));
    case 'step':
      return (
        'Weekly step',
        switch (WeekStep.fromJson(p)) {
          null => 'Stopped',
          final step => stepTitle(step, clock24: true),
        },
      );
    case 'breathStep':
      return (
        'Slow breathing',
        p['on'] == true ? 'Added as a habit' : 'Removed',
      );
    case 'breath':
      final exercise = BreathingExercise.values.asNameMap()[p['exercise']];
      return (
        'Breathing session',
        [
          if (exercise != null) exerciseWords(exercise).$1,
          '${p['minutes']} minutes',
        ].join(', '),
      );
    case 'craving':
      return ('Craving', 'Began. Help: ${_help(p)}');
    case 'cravingHelp':
      return (
        'Craving',
        '${p['stillThere'] == true ? 'Still there. ' : ''}'
            'Next help: ${_help(p)}',
      );
    case 'cravingEnd':
      return (
        'Craving',
        switch (CravingEnd.values.asNameMap()[p['end']]) {
          CravingEnd.passed => 'It passed',
          CravingEnd.smoked => 'Smoked',
          CravingEnd.noAnswer => 'No answer',
          null => 'Smoking taken back',
        },
      );
    case 'catchUp':
      return (
        'Days away',
        '${date('from')} to ${date('to')}, '
            '${number('perDay')} ${p['perDay'] == 1 ? 'cigarette' : 'cigarettes'} '
            'a day',
      );
    case 'away':
      return ('Days away', '${date('from')} to ${date('to')}');
    case 'milestone':
      final milestone = Milestone.fromJson(p, name: _name(names[p['lungId']]));
      return (
        'Milestone',
        milestone == null
            ? ''
            : '${milestoneTitle(milestone)}, on ${longDate(milestone.day)}',
      );
    case 'milestonesSeen':
      return ('Milestones', 'Closed on the home screen');
    case 'weekSeen':
      return ('Weekly summary', 'Week ${p['week']}, seen or closed');
    case 'packPrice':
      final price = PackPrice.fromJson(p);
      return (
        'Price of a pack',
        price == null ? 'Removed' : packPriceText(price),
      );
    default:
      return (r.kind, '');
  }
}

String? _triggerName(Map<String, dynamic> p) =>
    switch (Trigger.values.asNameMap()[p['trigger']]) {
      null => p['trigger'] as String?,
      final trigger => triggerName(trigger),
    };

String _help(Map<String, dynamic> p) =>
    switch (CravingHelp.values.asNameMap()[p['help']]) {
      CravingHelp.move => 'walk or take the stairs',
      CravingHelp.leave => 'go somewhere else',
      CravingHelp.breathe => 'breathe slowly',
      CravingHelp.letPass => 'let it pass',
      null => '${p['help']}',
    };

String _prefs(Map<String, dynamic> p) {
  final scale = AqiScale.values.asNameMap()[p['aqiScale']];
  // Its first name (ADR-0029).
  final look = p['look'] == 'mochi'
      ? CharacterLook.fefu
      : CharacterLook.values.asNameMap()[p['look']];
  final backdrop = Backdrop.values.asNameMap()[p['backdrop']];
  return [
    if (p.containsKey('aqiScale'))
      'AQI scale: ${scale == null ? 'matches the location' : scaleName(scale)}',
    // "Not now" during onboarding, which was meant for the later types, too.
    if (p[NoticeType.eveningCheck.prefKey] == false &&
        p[NoticeType.milestone.prefKey] == false)
      'Notifications: all off'
    else
      for (final type in NoticeType.values)
        if (p[type.prefKey] case final on?)
          '${noticeTypeName(type)}: ${_onOff(on)}',
    if (p.containsKey('look'))
      'Look: ${look == null ? p['look'] : lookWords(look).$1}',
    if (p.containsKey('backdrop'))
      'Background: ${switch (backdrop) {
        null => p['backdrop'] ?? 'automatic',
        final picked => backdropName(picked),
      }}',
  ].join('. ');
}

String _plan(Map<String, dynamic> p, int day) {
  final from =
      'from ${longDate(p['on'] as int? ?? day)}, '
      'coming from ${p['from']} a day';
  final aim = FinalGoal.fromJson(p['aim'] as Map<String, dynamic>?);
  return [
    if (p.containsKey('goal'))
      switch (PlanAction.values.asNameMap()[p['goal']]) {
        PlanAction.quit => 'Stop smoking $from',
        PlanAction.cutDown => 'Cut down week by week $from',
        _ =>
          'No smoking goal with a day. '
              '${aim == null ? 'No final goal' : 'Final goal: ${goalTitle(aim)}'}',
      },
    if (p[PlanAction.mask.name] case final on?)
      'Wear an N95 on bad-air days: ${_yesNo(on)}',
    if (p[PlanAction.purifier.name] case final on?)
      'Get an air purifier: ${_yesNo(on)}',
    if (p['postponed'] == true) 'Not ready for a stop day yet',
  ].join('. ');
}
