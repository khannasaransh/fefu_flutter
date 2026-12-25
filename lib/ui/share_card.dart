import 'package:flutter/material.dart';
import 'package:lung_model/lung_model.dart' show Mood;

import '../data/app_store.dart';
import '../data/comparison.dart';
import '../data/progress.dart';
import '../data/week_summary.dart';
import 'lung_character.dart';
import 'open_sky.dart';
import 'words.dart';

/// A lung to draw on a card, with a few words below it where there are two.
typedef CardLung = ({double health, Mood mood, String? caption});

/// What a card can say, and which lungs it shows. The cigarettes, the city and
/// the name are private, and stay off it until the user turns them on
/// (ADR-0047).
class CardWords {
  const CardWords({
    required this.when,
    required this.title,
    this.note,
    this.cigarettes,
    this.city,
    required this.name,
    this.lungs = const [],
    this.pm25,
  });

  /// "Day 21", "In 7 days", a date or a question.
  final String when;
  final String title;
  final String? note;
  final String? cigarettes;

  /// Null when the app knows only the rough area.
  final String? city;

  /// The lung's.
  final String name;

  /// None for the lung as it is now.
  final List<CardLung> lungs;

  /// What is in the air, in µg/m³, or null for the air of today.
  final double? pm25;
}

const _atThisRate = 'at this rate';

/// "From 6.1 to 2.4 years lost", with the same numbers as in Trends.
String yearsLostTitle(double before, double now) {
  final from = timeSpan(before), to = timeSpan(now);
  if (to == timeSpan(0)) return 'From $from lost to none';
  bool inMonths(double years) => roundedYears(years) < 1;
  // The unit is said once if it is the same. Nothing at all has none.
  final start = roundedYears(before) == 0 || inMonths(before) == inMonths(now)
      ? from.split(' ').first
      : from;
  // Kept together, so that no line is only "lost".
  return 'From $start to $to\u00A0lost';
}

String? _named(String? place) =>
    place == Place.unnamed || place == '' ? null : place;

String _aDay(double n) => '${cigaretteCount(n)} a day';

/// "From 10 to 4 cigarettes a day", or null when that is not fewer.
String? _fewerCigarettes(
  double before,
  double now, {
  bool guessedBefore = false,
  bool guessedNow = false,
}) {
  final from = count(before);
  if (from == count(now) || smokesMore(before: before, now: now)) return null;
  // As in Trends, the usual amount must not pass for what was logged. Said once,
  // it goes for both.
  return 'From ${guessedBefore ? 'about ' : ''}$from '
      'to ${guessedNow && !guessedBefore ? 'about ' : ''}${_aDay(now)}';
}

/// What there is to share about the time until now, the longest time first.
/// Empty when there is no progress that the user would see in Trends.
List<({int? days, CardWords words})> progressCards(AppSnapshot app) {
  final lung = app.lung;
  if (lung == null) return const [];
  return [
    for (final Progress(:days, :before, :now) in progressOf(lung))
      if (roundedYears(now.yearsLost) < roundedYears(before.yearsLost))
        (
          days: days,
          words: CardWords(
            when: days == null ? 'Day ${lung.days.length}' : 'In $days days',
            title: yearsLostTitle(before.yearsLost, now.yearsLost),
            note: _atThisRate,
            cigarettes: _fewerCigarettes(
              before.smoked,
              now.smoked,
              guessedBefore: before.guessed,
              guessedNow: now.guessed,
            ),
            city: _named(app.place?.shortLabel),
            name: lung.name,
          ),
        ),
  ];
}

/// What a card says about this [milestone], or null when it is not for sharing:
/// years that a dead lung won back, or that came while more was smoked.
CardWords? milestoneCard(AppSnapshot app, Milestone milestone) {
  final lung = app.lung;
  if (lung == null) return null;
  final usual = lung.usualAtBirth;
  final then = standingOn(lung, milestone.day);
  final city = then == null
      ? null
      : _named(lung.places[milestone.day - lung.days.first.day]);
  CardWords words(String title, {String? note, String? cigarettes}) =>
      CardWords(
        when: longDate(milestone.day),
        title: title,
        note: note,
        cigarettes: cigarettes,
        city: city,
        name: lung.name,
      );
  switch (milestone.kind) {
    case MilestoneKind.inARow || MilestoneKind.smokeFree:
      return words(
        milestoneTitle(milestone),
        cigarettes: then == null || count(usual) == '0'
            ? null
            : 'Before: ${_aDay(usual)}',
      );
    case MilestoneKind.wonBack:
      if (milestone.lungId != lung.id ||
          then == null ||
          smokesMore(before: usual, now: then.smoked)) {
        return null;
      }
      return words(
        '${timeSpan(milestone.amount.toDouble())} won back',
        note: _atThisRate,
        cigarettes: _fewerCigarettes(
          usual,
          then.smoked,
          guessedNow: then.guessed,
        ),
      );
  }
}

/// What a card says about this [week], or null when it is not for sharing: too
/// little is known, or more was smoked than in the week before.
CardWords? weekSummaryCard(AppSnapshot app, WeekSummary week) {
  final lung = app.lung, before = week.before;
  if (lung == null ||
      !week.isKnown ||
      before != null && smokesMore(before: before.smoked, now: week.smoked)) {
    return null;
  }
  final now = week.yearsLost, then = before?.yearsLost;
  final isSame = then == null || roundedYears(then) == roundedYears(now);
  final first = week.from - lung.days.first.day;
  final places = placesByDays(
    lung.places.sublist(first, first + week.to - week.from + 1),
  );
  return CardWords(
    when: dateSpan(week.from, week.to),
    title: isSame ? '${timeSpan(now)}\u00A0lost' : yearsLostTitle(then, now),
    note: switch (week.causes) {
      // Smoking is private, so then the card gives no reason.
      (more: [WeekCause.air], less: _) when !isSame && now > then =>
        '$_atThisRate, because the air was worse',
      (more: _, less: [WeekCause.air]) when !isSame && now < then =>
        '$_atThisRate, because the air was better',
      _ => _atThisRate,
    },
    cigarettes:
        (before == null
            ? null
            : _fewerCigarettes(
                before.smoked,
                week.smoked,
                guessedBefore: before.guessed,
                guessedNow: week.guessed,
              )) ??
        '${week.guessed ? 'About ' : ''}${_aDay(week.smoked)}',
    city: _named(places.first),
    name: lung.name,
    lungs: [(health: week.end.health, mood: week.end.mood, caption: null)],
    pm25: week.pm25,
  );
}

/// What a card says about this [comparison], or null when one of the two lungs
/// dies: that is no picture to send around.
CardWords? comparisonCard(AppSnapshot app, Comparison comparison) {
  final Comparison(:real, :other, :perDay, :air, :n95, :purifier, :ahead) =
      comparison;
  final lung = app.lung;
  if (lung == null || real.diedDay != null || other.diedDay != null) {
    return null;
  }
  final smoked = count(real.smoked);
  final sameAmount = perDay == null || '$perDay' == smoked;
  final changes = [
    if (!sameAmount)
      perDay == 0
          ? 'did not smoke'
          // Someone who does not smoke must not look as if they did.
          : smoked == '0'
          ? 'smoked'
          : 'smoked ${perDay < real.smoked ? 'less' : 'more'}',
    if (air != null) 'lived elsewhere',
    if (n95.picked case final on?) 'wore ${on ? 'an' : 'no'} N95 outside',
    if (purifier.picked case final on?) 'had ${on ? 'an' : 'no'} air purifier',
  ];
  if (changes.isEmpty) return null;
  final from = real.yearsLost.last, to = other.yearsLost.last;
  final own = _named(air?.ownPlaces.firstOrNull);
  return CardWords(
    when: 'What if I ${wordList(changes)}?',
    title: roundedYears(from) == roundedYears(to)
        ? '${timeSpan(to)}\u00A0lost either way'
        : yearsLostTitle(from, to),
    note: ahead ? 'in $planDays days, $_atThisRate' : _atThisRate,
    cigarettes: sameAmount
        ? null
        : '${_aDay(perDay.toDouble())} instead of $smoked',
    city: air == null
        ? _named(app.place?.shortLabel)
        // Alone, it would pass for the one the user lives in.
        : '${air.city.shortLabel} instead of ${own ?? 'where I live'}',
    name: lung.name,
    lungs: [
      for (final (it, caption) in [
        (real, ahead ? 'If nothing changes' : 'As it was'),
        (other, 'What if'),
      ])
        (health: it.health.last, mood: it.end.mood, caption: caption),
    ],
  );
}

/// How large a card is, in the app's own units. A picture of it has three times
/// as many pixels each way: the size that stories and posts are shown in.
enum CardShape {
  tall(Size(360, 640)),
  square(Size(360, 360));

  const CardShape(this.size);
  final Size size;

  static const pixels = 3.0;
}

/// The picture itself: the lung as it is now, in its look and backdrop, with
/// today's air. The same on every device, whatever its text size.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.app,
    required this.words,
    required this.shape,
    this.city,
    this.showCigarettes = false,
    this.showName = false,
  });
  final AppSnapshot app;
  final CardWords words;
  final CardShape shape;

  /// The one to show, if any.
  final String? city;
  final bool showCigarettes;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final lung = app.lung!;
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final tall = shape == CardShape.tall;
    TextStyle style(double size, FontWeight weight) =>
        theme.textTheme.bodyMedium!.copyWith(
          color: ink,
          fontSize: size,
          fontWeight: weight,
          height: 1.25,
          letterSpacing: 0,
        );
    final align = tall ? TextAlign.center : TextAlign.start;

    final headline = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: tall
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          words.when,
          textAlign: align,
          style: style(tall ? 18 : 15, FontWeight.w500),
        ),
        SizedBox(height: tall ? 6 : 4),
        Text(
          words.title,
          textAlign: align,
          style: style(
            tall ? 38 : 27,
            FontWeight.w700,
          ).copyWith(height: 1.08, letterSpacing: tall ? -1 : -0.6),
        ),
        if (words.note case final note?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              note,
              textAlign: align,
              style: style(tall ? 18 : 15, FontWeight.w500),
            ),
          ),
      ],
    );
    final lungs = words.lungs.isNotEmpty
        ? words.lungs
        : [(health: lung.state.health, mood: lung.state.mood, caption: null)];
    final drawn = [
      for (final (:health, :mood, :caption) in lungs)
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: AspectRatio(
                aspectRatio: lungShape,
                child: Semantics(
                  image: true,
                  label: caption ?? 'Your lung',
                  child: LungCharacter(
                    look: app.look,
                    health: health,
                    mood: mood,
                    playful: false,
                  ),
                ),
              ),
            ),
            if (caption != null)
              Text(caption, style: style(14, FontWeight.w500)),
          ],
        ),
    ];
    final figure = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Flex(
            // Two have no room side by side next to the words.
            direction: tall ? Axis.horizontal : Axis.vertical,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final lung in drawn) Flexible(child: lung)],
          ),
        ),
        if (showName)
          Text(
            words.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style(tall ? 20 : 15, FontWeight.w700),
          ),
      ],
    );
    final details = [
      if (city case final city?) (Icons.place, city),
      if (showCigarettes)
        if (words.cigarettes case final smoked?) (Icons.smoking_rooms, smoked),
    ];

    return MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: SizedBox.fromSize(
        size: shape.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            OpenSky(
              pm25: words.pm25 ?? lung.today.pm25,
              backdrop: app.backdrop,
              hasSun: false,
            ),
            Padding(
              // Apps lay their own buttons over the top and bottom of a story.
              padding: tall
                  ? const EdgeInsets.fromLTRB(24, 84, 24, 92)
                  : const EdgeInsets.fromLTRB(22, 20, 22, 16),
              child: Column(
                children: [
                  if (tall) ...[
                    headline,
                    const SizedBox(height: 16),
                    Expanded(child: figure),
                  ] else
                    Expanded(
                      child: Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            flex: 12,
                            // Letters differ from one system to the next.
                            child: LayoutBuilder(
                              builder: (_, box) => FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: box.maxWidth,
                                  child: headline,
                                ),
                              ),
                            ),
                          ),
                          Expanded(flex: 10, child: figure),
                        ],
                      ),
                    ),
                  if (details.isNotEmpty) ...[
                    SizedBox(height: tall ? 14 : 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (icon, text) in details)
                          _Detail(icon, text, style(14, FontWeight.w500)),
                      ],
                    ),
                  ],
                  SizedBox(height: tall ? 18 : 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: 12,
                    children: [
                      Text(appName, style: style(20, FontWeight.w700)),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Estimate, not medical advice',
                            style: style(13, FontWeight.w500),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Something that the user chose to show.
class _Detail extends StatelessWidget {
  const _Detail(this.icon, this.text, this.style);
  final IconData icon;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Icon(icon, size: 16, color: style.color),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
    ),
  );
}
