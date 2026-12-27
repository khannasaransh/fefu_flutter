import 'package:airapp_flutter/data/milestones.dart';
import 'package:airapp_flutter/data/notices.dart';
import 'package:airapp_flutter/ui/words.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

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

  test('the hours of a clock with 12 of them', () {
    expect(
      [
        for (final hour in [0, 9, 12, 21, 24])
          clock(hour * 60 + 5, clock24: false),
      ],
      ['12:05 AM', '9:05 AM', '12:05 PM', '9:05 PM', '12:05 AM'],
    );
  });

  test('money reads as people write it', () {
    expect(
      [
        for (final (amount, currency) in const [
          (190.0, 'INR'),
          (120000.0, 'INR'),
          (1234567.0, 'USD'),
          (9.5, 'EUR'),
          (0.05, 'KWD'),
          (40000.0, 'IDR'),
          (199.5, 'JPY'),
          (12.0, 'CAD'),
          (12.4, 'CHF'),
        ])
          moneyText(amount, currency),
      ],
      [
        '₹190',
        '₹1,20,000',
        '\$1,234,567',
        '€9.50',
        'KWD\u00a00.050',
        'IDR\u00a040,000',
        '¥200',
        'CA\$12',
        'CHF\u00a012.40',
      ],
    );
  });

  test('savings show no cents from a hundred on', () {
    expect(
      savings([
        (currency: 'EUR', amount: 99.25),
        (currency: 'INR', amount: 2400.75),
      ]),
      '€99.25 and ₹2,401',
    );
  });

  test('a span of days says the month and the year only once', () {
    String span(DateTime from, DateTime to) => dateSpan(dayOf(from), dayOf(to));
    expect(span(DateTime(2026, 3), DateTime(2026, 3, 7)), '1 to 7 Mar 2026');
    expect(
      span(DateTime(2026, 2, 26), DateTime(2026, 3, 4)),
      '26 Feb to 4 Mar 2026',
    );
    expect(
      span(DateTime(2026, 12, 29), DateTime(2027, 1, 4)),
      '29 Dec 2026 to 4 Jan 2027',
    );
  });

  Milestone milestone(MilestoneKind kind, int amount) => Milestone(
    kind: kind,
    amount: amount,
    day: 0,
    lungId: 'lung',
    lungName: 'Puff',
  );

  test('milestones say what was reached, and years only at this rate', () {
    expect(
      [
        milestone(MilestoneKind.smokeFree, 1),
        milestone(MilestoneKind.smokeFree, 14),
        milestone(MilestoneKind.inARow, 7),
        milestone(MilestoneKind.wonBack, 1),
        milestone(MilestoneKind.wonBack, 5),
      ].map(milestoneTitle),
      [
        'First smoke-free day',
        '14 smoke-free days in all',
        '7 smoke-free days in a row',
        'Puff won back 1 year, at this rate',
        'Puff won back 5 years, at this rate',
      ],
    );
  });

  test('years of a lung that is gone are not “at this rate” any more', () {
    String title(Milestone m) => milestoneTitle(m, isGone: true);
    expect(
      title(milestone(MilestoneKind.wonBack, 2)),
      'Puff had won back 2 years',
    );
    expect(title(milestone(MilestoneKind.inARow, 7)), endsWith('in a row'));
  });

  test('a broken row is not mentioned, and the total stays', () {
    String line(int inAll, int thisMonth, int inARow) => smokeFreeLine(
      SmokeFreeDays(inAll: inAll, thisMonth: thisMonth, inARow: inARow),
    );
    expect(line(11, 11, 0), '11 smoke-free days this month');
    expect(
      line(34, 11, 5),
      '11 smoke-free days this month, 34 in all, 5 in a row now',
    );
    expect(line(34, 0, 0), '34 smoke-free days in all');
    expect(line(1, 1, 1), '1 smoke-free day this month');
  });

  test('a warning is about the digital lung, and leaves room for doubt', () {
    for (final type in [NoticeType.critical, NoticeType.infection]) {
      final (title, body) = noticeWords(
        Notice(type, DateTime(2026, 3, 1, 9), lungName: 'Puff'),
      );
      expect(title, startsWith('Your digital lung may '));
      expect(body, contains('Puff'));
    }
  });

  test('no notification speaks of a craving, a slip or cigarettes', () {
    final at = DateTime(2026, 3, 1, 9);
    final all = [
      for (final type in NoticeType.values)
        // The server words those about the air.
        if (type != NoticeType.milestone && type != NoticeType.air)
          Notice(type, at, lungName: 'Puff'),
      for (final kind in MilestoneKind.values)
        Notice(
          NoticeType.milestone,
          at,
          lungName: 'Puff',
          milestones: [milestone(kind, 7)],
        ),
      Notice(
        NoticeType.milestone,
        at,
        lungName: 'Puff',
        milestones: [
          for (final kind in MilestoneKind.values) milestone(kind, 7),
        ],
      ),
    ];
    final told = RegExp(
      'crav|slip|cigarette|relapse|fail|lost',
      caseSensitive: false,
    );
    for (final (title, body) in all.map(noticeWords)) {
      expect('$title $body', isNot(matches(told)));
    }
    final (title, body) = noticeWords(all.last);
    expect(title, '7 smoke-free days in a row');
    expect(
      body,
      'And: 7 smoke-free days in all. Puff won back 7 years, at this rate.',
    );
  });
}
