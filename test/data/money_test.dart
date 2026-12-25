import 'package:airapp_flutter/data/app_store.dart';
import 'package:airapp_flutter/data/currencies.dart';
import 'package:airapp_flutter/data/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lung_model/lung_model.dart';

import '../fakes.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late AppStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 3, 1, 9);
    store = AppStore(db: db, clock: () => now, air: FakeAir());
  });
  tearDown(() => db.close());

  Future<void> born({double baseline = 10}) => store.completeOnboarding(
    lungName: 'Puff',
    age: 30,
    baseline: baseline,
    place: delhi,
  );

  /// ₹10 a cigarette, unless told otherwise.
  Future<void> price([double price = 200, String currency = 'INR']) =>
      store.setPackPrice(
        PackPrice(price: price, cigarettes: 20, currency: currency),
      );

  /// Enters the totals from the day [from] of March on, or nothing where one is
  /// null. Ends in the morning after the last one.
  Future<void> days(int from, List<int?> totals) async {
    for (final (i, total) in totals.indexed) {
      now = DateTime(2026, 3, from + i, 22);
      await store.load();
      if (total != null) await store.setTodayTotal(total);
    }
    now = DateTime(2026, 3, from + totals.length, 9);
  }

  Future<MoneySaved?> money() async => (await store.load()).money;

  /// Such as "INR 80", or "EUR 5, INR 80".
  Future<String> saved() async => [
    for (final (:currency, :amount) in (await money())!.amounts)
      '$currency ${amount.toStringAsFixed(2).replaceFirst('.00', '')}',
  ].join(', ');

  test('there is none without a price', () async {
    await born();
    await days(1, [5, 5]);
    expect(await money(), isNull);
  });

  test('fewer cigarettes than at the start save their price', () async {
    await born();
    await price();
    await days(1, [10, 4, 0]);
    // 6 and 10 fewer. The first day was only a part, so it is left out.
    expect(await saved(), 'INR 160');
    final it = (await money())!;
    expect(it.usual, 10);
    expect(it.since, dayOf(DateTime(2026, 3, 2)));
  });

  test('today counts once it is over', () async {
    await born();
    await price();
    await days(1, [10, 4]);
    await store.setTodayTotal(1);
    expect(await saved(), 'INR 60');
    now = DateTime(2026, 3, 4, 0, 5);
    expect(await saved(), 'INR 150');
  });

  test('a lower usual amount later changes nothing', () async {
    await born();
    await price();
    await days(1, [10, 4]);
    await store.updateHabits(baseline: 4);
    await days(3, [4]);
    expect(await saved(), 'INR 120');
    expect((await money())!.usual, 10);
  });

  test('a wrong usual amount can be corrected on the first day', () async {
    await born(baseline: 100);
    await price();
    await store.updateHabits(baseline: 10);
    await days(1, [10, 4]);
    expect(await saved(), 'INR 60');
  });

  test('stopping on the first day is not a correction', () async {
    await born();
    await price();
    await store.updateHabits(baseline: 0);
    await days(1, [0, 0]);
    expect(await saved(), 'INR 100');
  });

  test('more cigarettes than before are no savings', () async {
    await born();
    await price();
    await days(1, [10, 14, 12]);
    expect(await saved(), '');
  });

  test('days with more count against days with fewer', () async {
    await born();
    await price();
    await days(1, [10, 14, 3]);
    expect(await saved(), 'INR 30');
  });

  test('days without an answer do not count', () async {
    await born();
    await price();
    await days(1, [10, 4, null, null, 4]);
    expect(await saved(), 'INR 120');
  });

  test('nor do they once a lower usual amount stands in for them', () async {
    await born();
    await price();
    await days(1, [10]);
    await store.updateHabits(baseline: 4);
    await days(2, [null, null]);
    expect(await saved(), '');
  });

  test('an answer about days away counts', () async {
    await born();
    await price();
    await days(1, [10]);
    now = DateTime(2026, 3, 8, 9);
    expect((await store.load()).phase, AppPhase.catchUp);
    expect(await saved(), '');
    await store.answerCatchUp(4);
    expect(await saved(), 'INR 360'); // 6 days, 2 to 7 March
  });

  test('someone who has stopped is not asked, and still saves', () async {
    await born();
    await price();
    await days(1, [10]);
    await store.updateHabits(baseline: 0);
    await days(2, [null, null, null]);
    expect(await saved(), 'INR 300');
  });

  test('a new price counts from its day on', () async {
    await born();
    await price();
    await days(1, [10, 5, 5]);
    expect(await saved(), 'INR 100');
    await price(400);
    expect(await saved(), 'INR 100');
    await days(4, [5]);
    expect(await saved(), 'INR 200');
    expect((await money())!.price.price, 400);
  });

  test('the first price also covers the days before it', () async {
    await born();
    await days(1, [10, 5, 5]);
    await price(100);
    // A slip of the finger, put right on the same day.
    await price(200);
    expect(await saved(), 'INR 100');
  });

  test('the size of the pack counts, too', () async {
    await born();
    await store.setPackPrice(
      const PackPrice(price: 135, cigarettes: 10, currency: 'INR'),
    );
    await days(1, [10, 8]);
    expect(await saved(), 'INR 27');
  });

  test('two currencies are never added up', () async {
    await born();
    await price();
    await days(1, [10, 5]);
    await price(8, 'EUR');
    await days(3, [0]);
    expect(await saved(), 'EUR 4, INR 50');
  });

  test('fewer in one currency do not hide more in another', () async {
    await born();
    await price();
    await days(1, [10, 15, 15, 15]);
    await price(8, 'EUR');
    await days(5, [8]);
    expect(await saved(), '');
  });

  test('the currency paid in last comes first', () async {
    await born();
    await price(8, 'EUR');
    await days(1, [10, 5]);
    await price();
    await days(3, [5]);
    expect(await saved(), 'INR 50, EUR 2');
    await price(8, 'EUR');
    await days(4, [5]);
    expect(await saved(), 'EUR 4, INR 50');
  });

  test('taking a price away and entering it again corrects the past', () async {
    await born();
    await price(20);
    await days(1, [10, 5]);
    expect(await saved(), 'INR 5');
    await store.setPackPrice(null);
    expect(await money(), isNull);
    await days(3, [5]);
    await price(200);
    expect(await saved(), 'INR 100');
  });

  test('the price entered last counts, also after a flight west', () async {
    await born();
    now = DateTime(2026, 3, 10, 1);
    await price(100);
    now = DateTime(2026, 3, 9, 23);
    await price(200);
    now = DateTime(2026, 3, 10, 9);
    await price(300);
    expect((await money())!.price.price, 300);
  });

  test('it goes on with the next lung', () async {
    await born(baseline: 60);
    await price();
    await days(1, List.filled(28, 50));
    now = DateTime(2026, 4, 20, 9);
    await store.answerCatchUp(50);
    await store.refreshAir();
    expect((await store.load()).phase, AppPhase.dead);
    now = DateTime(2026, 4, 21, 9);
    await store.startNewLung('Second Wind');
    // 2 March to 19 April, and not the days without a lung or an answer.
    expect(await saved(), 'INR 4900');
    await store.setTodayTotal(50);
    now = DateTime(2026, 4, 22, 9);
    expect(await saved(), 'INR 5000');
  });

  test('someone who never smoked has none', () async {
    await born(baseline: 0);
    await price();
    await days(1, [null, null]);
    expect(await money(), isNull);
  });

  test('it survives a restart', () async {
    await born();
    await price(9.5, 'EUR');
    await days(1, [10, 0]);
    store = AppStore(db: db, clock: () => now, air: FakeAir());
    expect(await saved(), 'EUR 4.75');
  });

  group('currency', () {
    test('is suggested from the country', () {
      expect(
        [
          for (final country in [
            'IN',
            'US',
            'GB',
            'DE',
            'BG',
            'CW',
            'LS',
            'in',
          ])
            Currency.ofCountry(country)?.code,
        ],
        ['INR', 'USD', 'GBP', 'EUR', 'EUR', 'XCG', 'LSL', 'INR'],
      );
      expect(Currency.ofCountry(null), isNull);
      expect(Currency.ofCountry('XX'), isNull);
    });

    test('each country has one, and each code is there once', () {
      final countries = [
        for (final c in Currency.all) ...c.countries.split(' '),
      ]..remove('');
      expect(countries.toSet(), hasLength(countries.length));
      final codes = [for (final c in Currency.all) c.code];
      expect(codes.toSet(), hasLength(codes.length));
      for (final c in countries) {
        if (c.isNotEmpty) expect(c, hasLength(2));
      }
    });

    test('one that this version does not know keeps its code', () {
      expect(Currency.of('ABC').symbol, 'ABC');
    });
  });

  group('a typed price', () {
    for (final (text, currency, value) in const [
      ('190', 'INR', 190.0),
      ('9.50', 'EUR', 9.5),
      ('9,50', 'EUR', 9.5),
      ('9,5', 'EUR', 9.5),
      ('40.000', 'IDR', 40000.0),
      ('40,000', 'IDR', 40000.0),
      ('1,20,000', 'INR', 120000.0),
      ('1,200.50', 'INR', 1200.5),
      ('1.200,50', 'EUR', 1200.5),
      ('1.250', 'KWD', 1.25),
      ('9.', 'USD', 9.0),
      ('.5', 'KWD', 0.5),
      ('0.125', 'EUR', 0.125),
      ('0,500', 'USD', 0.5),
      ('', 'USD', null),
      ('.', 'USD', null),
      ('0', 'USD', null),
      ('9.5.5', 'USD', null),
    ]) {
      test('“$text” in $currency is $value', () {
        expect(parsePrice(text, Currency.of(currency)), value);
      });
    }
  });
}
