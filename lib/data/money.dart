import 'package:lung_model/lung_model.dart';

import 'currencies.dart';

/// What the user pays for cigarettes.
class PackPrice {
  const PackPrice({
    required this.price,
    required this.cigarettes,
    required this.currency,
  });

  /// Null when the user took the price away.
  static PackPrice? fromJson(Map<String, dynamic> j) => j['price'] == null
      ? null
      : PackPrice(
          price: (j['price'] as num).toDouble(),
          cigarettes: j['cigarettes'] as int,
          currency: j['currency'] as String,
        );

  final double price;

  /// How many are in a pack.
  final int cigarettes;

  /// Its ISO code.
  final String currency;

  double get perCigarette => price / cigarettes;

  Map<String, dynamic> toJson() => {
    'price': price,
    'cigarettes': cigarettes,
    'currency': currency,
  };
}

/// What someone has not spent on cigarettes since they began to use the app
/// (ADR-0049).
class MoneySaved {
  const MoneySaved({
    required this.price,
    required this.amounts,
    required this.usual,
    required this.since,
  });

  /// Works it out from the [finished] days of the user, through all their
  /// lungs. They said on the day [start] that they smoke [usual] a day.
  /// [prices] has at least one: the last of each day that has any, in the order
  /// they were entered.
  factory MoneySaved.of(
    Iterable<ResolvedDay> finished, {
    required double usual,
    required int start,
    required Map<int, PackPrice> prices,
  }) {
    // Nothing better is known about the days before the first one.
    PackPrice priceOn(int day) =>
        prices.entries.where((e) => e.key <= day).lastOrNull?.value ??
        prices.values.first;
    final sums = <String, double>{};
    var fewer = 0.0;
    for (final d in finished) {
      // Part of the first day was over, and nobody knows what was smoked in it.
      if (d.day <= start) continue;
      // Whoever has stopped is not asked every evening, so for them no answer
      // means none, as for smoke-free days.
      if (!d.answered && d.cigarettes > 0) continue;
      final PackPrice(:currency, :perCigarette) = priceOn(d.day);
      fewer += usual - d.cigarettes;
      // Taken out first, so that the latest is at the end.
      sums[currency] =
          (sums.remove(currency) ?? 0) + (usual - d.cigarettes) * perCigarette;
    }
    return MoneySaved(
      price: prices.values.last,
      amounts: [
        // More in one currency cannot be taken off another one, but it must not
        // pass for savings either.
        if (fewer > 0)
          for (final MapEntry(key: currency, value: amount)
              in sums.entries.toList().reversed)
            // Less is only a rounding error.
            if (amount >= 0.01) (currency: currency, amount: amount),
      ],
      usual: usual,
      since: start + 1,
    );
  }

  /// What a pack costs now.
  final PackPrice price;

  /// One for each currency that the user has paid in, latest first. Empty when
  /// nothing was saved. Days with more cigarettes than before count against
  /// the others, but they never add up to a loss here.
  final List<({String currency, double amount})> amounts;

  /// Cigarettes a day at the start, which all days are held against.
  final double usual;

  /// The first day that counts.
  final int since;
}

/// The price in [text], or null if it is none. Knows "9.50" and "9,50", and
/// "40.000" and "40,000" for forty thousand.
double? parsePrice(String text, Currency currency) {
  final typed = text.trim();
  if (!RegExp(r'^[\d.,]*\d[\d.,]*$').hasMatch(typed)) return null;
  final last = typed.lastIndexOf(RegExp('[.,]'));
  if (last < 0) return _positive(typed);
  final before = typed.substring(0, last), after = typed.substring(last + 1);
  // Three digits after the last sign are thousands, unless the money has that
  // many decimals. "0.125" is not a hundred and twenty-five.
  if (after.length == 3 &&
      currency.decimals != 3 &&
      before.startsWith(RegExp('[1-9]'))) {
    return _positive('$before$after'.replaceAll(RegExp('[.,]'), ''));
  }
  // A sign for thousands is never the one for decimals.
  if (before.contains(typed[last])) return null;
  return _positive('${before.replaceAll(RegExp('[.,]'), '')}.${after}0');
}

double? _positive(String number) => switch (double.tryParse(number)) {
  final n? when n > 0 => n,
  _ => null,
};
