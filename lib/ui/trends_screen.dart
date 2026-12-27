import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_controller.dart';
import '../data/app_store.dart';
import '../data/week_summary.dart';
import 'craving_screen.dart';
import 'memorial_screen.dart';
import 'motion.dart';
import 'pack_price_sheet.dart';
import 'share_card.dart';
import 'share_screen.dart';
import 'theme.dart';
import 'trigger_words.dart';
import 'week_summary_screen.dart';
import 'words.dart';

const _shownDays = 30;
const _fewMilestones = 3;

/// Checked for colour-blind safety and contrast on both surfaces.
({Color air, Color smoked}) seriesColours(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? (air: const Color(0xFF3987E5), smoked: const Color(0xFFD95926))
    : (air: const Color(0xFF2A78D6), smoked: const Color(0xFFEB6834));

typedef _Day = ({
  int day,
  double air,
  double smoked,

  // Nothing was logged, so [smoked] is the usual amount.
  bool guessed,
  double yearsLost,
  double health,
});

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});
  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  var _table = false, _allMilestones = false;

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null) return const Scaffold();
    // None while the user waits with a new lung.
    final all = lung == null ? const <_Day>[] : _daysOf(lung);
    final days = all.sublist(max(0, all.length - _shownDays));
    final colours = seriesColours(context);

    // Each leads to more, on one panel so that the charts stay the main thing.
    final more = [
      if (lung != null) ...[
        _Link(
          icon: Icons.calendar_today_outlined,
          title: 'Your week',
          detail: switch (weekSummaries(lung).lastOrNull) {
            null => firstWeekLine(lung),
            final week => '${dateSpan(week.from, week.to)}. ${weekLine(week)}',
          },
          path: '/week',
        ),
        const _Link(
          icon: Icons.compare_arrows,
          title: 'What if?',
          detail: 'Fewer cigarettes, another city, an N95 or a purifier',
          path: '/compare',
        ),
      ],
      if (app.smokeFreeDays != null) const _MoneyTile(),
      if (app.smokeFreeDays != null || app.triggers.all.isNotEmpty)
        _Link(
          icon: Icons.psychology_alt_outlined,
          title: 'What sets it off',
          detail: triggerLine(app.triggers),
          path: '/triggers',
        ),
    ];
    final reached = app.milestones;
    final shown = _allMilestones ? reached : reached.take(_fewMilestones);

    return Scaffold(
      body: PageBody(
        maxWidth: 760,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const PageTitle('Trends'),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (lung != null)
                    Flexible(
                      child: TextButton(
                        onPressed: () => setState(() => _table = !_table),
                        child: Text(
                          _table ? 'Show as charts' : 'Show as table',
                        ),
                      ),
                    ),
                  if (progressCards(app).isNotEmpty)
                    Builder(
                      builder: (button) => IconButton(
                        tooltip: 'Share your progress',
                        onPressed: () => openShare(button),
                        icon: const Icon(Icons.share_outlined),
                      ),
                    ),
                ],
              ),
            ],
          ),
          Text(
            lung == null
                ? 'The charts come back with a new lung.'
                : '${days.length == 1 ? 'First day' : 'Last ${days.length} days'}. '
                      'Today is not over yet.',
          ),
          const SizedBox(height: 20),
          if (lung != null) ...[
            if (_table)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _DayTable(days: days),
                ),
              )
            else
              ChartCard(
                title: 'Years lost',
                note: '${timeSpan(days.last.yearsLost)}, at this rate',
                chart: _LineChart(
                  days: days,
                  value: (d) => d.yearsLost,
                  say: timeSpan,
                ),
              ),
            const SizedBox(height: 12),
          ],
          if (more.isNotEmpty)
            Card(
              child: Column(
                children: [
                  for (final (i, tile) in more.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 56),
                    tile,
                  ],
                ],
              ),
            ),
          const SectionTitle('Milestones'),
          if (app.smokeFreeDays case final days? when days.inAll > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(smokeFreeLine(days)),
            ),
          if (app.cravings.passed case final passed when passed > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(cravingsPassed(passed)),
            ),
          if (app.milestones.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                app.smokeFreeDays == null
                    ? 'The first one comes with fewer years lost.'
                    : 'They come with smoke-free days and with fewer years '
                          'lost, and they stay.',
              ),
            )
          else
            for (final m in shown)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(milestoneIcon(m)),
                title: Text(milestoneTitle(m, isGone: m.lungId != lung?.id)),
                subtitle: Text(longDate(m.day)),
                trailing: milestoneCard(app, m) == null
                    ? null
                    : ShareMilestone(m),
              ),
          if (reached.length > shown.length)
            TextButton(
              onPressed: () => setState(() => _allMilestones = true),
              child: Text('Show all ${reached.length} milestones'),
            ),
          if (lung != null && !_table) ...[
            const SizedBox(height: 28),
            ChartCard(
              title: 'Cigarettes a day',
              note:
                  '$_todaySoFar: ${_smoked(days.last)} and '
                  '${count(days.last.air)} from the air',
              legend: [('From air', colours.air), ('Smoked', colours.smoked)],
              chart: _DoseChart(days: days),
            ),
            const SizedBox(height: 12),
            ChartCard(
              title: 'Health',
              note: 'Now ${days.last.health.round()} of 100',
              chart: _LineChart(
                days: days,
                value: (d) => d.health,
                say: (health) => '${health.round()} of 100',
                high: 100,
              ),
            ),
          ],
          const SectionTitle('Memorial wall'),
          if (app.memorials.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text('No lung has died yet. Keep it that way.'),
            )
          else
            for (final m in app.memorials)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('${m.name}, reached ${m.age.toStringAsFixed(1)}'),
                subtitle: Text(
                  '${longDate(m.bornDay)} to ${longDate(m.diedDay)}\n'
                  '${causeOf(m.cause)}',
                ),
                isThreeLine: true,
              ),
        ],
      ),
    );
  }
}

/// A line that opens a screen of its own.
class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.title,
    required this.detail,
    required this.path,
  });
  final IconData icon;
  final String title;
  final String detail;
  final String path;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(detail),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => context.push(path, extra: openFrom(context)),
  );
}

/// What smoking less has saved, or how to see it (ADR-0049).
class _MoneyTile extends ConsumerWidget {
  const _MoneyTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appProvider).requireValue;
    final (title, detail) = switch (app.money) {
      null => ('Money saved', 'Add the price of a pack to see it'),
      // Whoever smokes more than before does not have to read that here.
      MoneySaved(amounts: [], :final usual, :final price) => (
        'Money saved',
        'Each cigarette fewer than ${count(usual)} a day saves '
            '${moneyText(price.perCigarette, price.currency)}',
      ),
      MoneySaved(:final amounts, :final usual, :final since) => (
        '${savings(amounts)} saved',
        'Since ${longDate(since)}, against the ${cigaretteCount(usual)} a '
            'day you used to smoke${app.habits.smokes ? '. Days without an answer are left out' : ''}',
      ),
    };
    return ListTile(
      leading: const Icon(Icons.savings_outlined),
      title: Text(title),
      subtitle: Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => askPackPrice(context),
    );
  }
}

IconData milestoneIcon(Milestone m) => switch (m.kind) {
  MilestoneKind.inARow || MilestoneKind.smokeFree => Icons.smoke_free,
  MilestoneKind.wonBack => Icons.trending_up,
};

const _todaySoFar = 'Today so far';

/// Home shows only what was logged, so an estimate must not pass for that.
String _smoked(_Day d) => d.guessed
    ? 'about ${count(d.smoked)} smoked (your usual amount)'
    : '${count(d.smoked)} smoked';

/// The date, except for today: the last day, and the only unfinished one.
String _dayName(List<_Day> days, int i) =>
    i == days.length - 1 ? _todaySoFar : shortDate(days[i].day);

List<_Day> _daysOf(Lung lung) => [
  for (final (i, s) in lung.states.indexed)
    (
      day: lung.days[i].day,
      air: lung.days[i].airSoFar,
      smoked: lung.days[i].cigarettes,
      // Today says 0 until something counts. A day that is over and has no
      // answer stays a guess, even if that is none.
      guessed: switch (lung.days[i]) {
        final d when d.logged != null => false,
        final d =>
          d.cigarettes > 0 ||
              i < lung.days.length - 1 && !d.answered && !d.smokeFree,
      },
      yearsLost: s.projectedYearsLost,
      health: s.health,
    ),
];

/// A chart on its own panel, with what it shows and the latest figure.
class ChartCard extends StatelessWidget {
  const ChartCard({
    super.key,
    required this.title,
    required this.note,
    required this.chart,
    this.legend = const [],
    this.height = 180,
    this.remarks = const [],
    this.folded = false,
  });
  final String title;
  final String note;
  final Widget chart;
  final List<(String, Color)> legend;
  final double height;

  /// What to know about the chart, in small print below it.
  final List<String> remarks;

  /// Shows only the title and the figure until it is opened.
  final bool folded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final drawing = [
      if (legend.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 8), child: Legend(legend)),
      const SizedBox(height: 16),
      SizedBox(
        height: height,
        child: DrawnIn(child: chart),
      ),
      for (final remark in remarks)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(remark, style: theme.textTheme.bodySmall),
        ),
    ];
    if (folded) {
      return Card(
        child: ExpansionTile(
          leading: const Icon(Icons.show_chart),
          title: Text(title),
          subtitle: Text(note),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: drawing,
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            Text(
              note,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            ...drawing,
          ],
        ),
      ),
    );
  }
}

/// A colour and a name for each series.
class Legend extends StatelessWidget {
  const Legend(this.entries, {super.key});
  final List<(String, Color)> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    children: [
      for (final (label, colour) in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: colour,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Flexible(child: Text(label)),
          ],
        ),
    ],
  );
}

/// Room for axis labels, which grow with the user's text size.
double labelSpace(BuildContext context, double normal) =>
    normal * max(1, MediaQuery.textScalerOf(context).scale(12) / 12);

/// How many dates fit side by side when [normal] do at the usual text size.
int labelsThatFit(BuildContext context, int normal) =>
    max(2, (normal * normal / labelSpace(context, normal * 1.0)).floor());

FlTitlesData _titles(BuildContext context, List<_Day> days, double step) {
  final style = Theme.of(context).textTheme.bodySmall;
  final every = max(1, (days.length / labelsThatFit(context, 5)).ceil());
  return FlTitlesData(
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: labelSpace(context, 36),
        interval: step,
        getTitlesWidget: (v, meta) => SideTitleWidget(
          meta: meta,
          child: Text(axisNumber(v), style: style, softWrap: false),
        ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: labelSpace(context, 28),
        interval: 1,
        getTitlesWidget: (v, meta) {
          final i = v.round();
          final shown = v == i && i >= 0 && i < days.length && i % every == 0;
          return SideTitleWidget(
            meta: meta,
            // The last date would be cut off at the edge.
            fitInside: SideTitleFitInsideData.fromTitleMeta(
              meta,
              distanceFromEdge: 0,
              enabled: i == days.length - 1,
            ),
            child: Text(shown ? shortDate(days[i].day) : '', style: style),
          );
        },
      ),
    ),
  );
}

FlGridData _grid(BuildContext context, double step) => FlGridData(
  drawVerticalLine: false,
  horizontalInterval: step,
  getDrawingHorizontalLine: (_) => FlLine(
    color: Theme.of(context).colorScheme.outlineVariant,
    strokeWidth: 1,
  ),
);

String axisNumber(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

/// A round step that gives about four grid lines.
double roundStep(double range) {
  final rough = max(range, 0.4) / 4;
  final unit = pow(10, (log(rough) / ln10).floor()).toDouble();
  return [1, 2, 5, 10].map((m) => m * unit).firstWhere((s) => s >= rough);
}

class _DoseChart extends StatelessWidget {
  const _DoseChart({required this.days});
  final List<_Day> days;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colours = seriesColours(context);
    // Today is an outline, faintly filled: it can still grow.
    BarChartRodStackItem part(int i, double from, double to, Color colour) =>
        i == days.length - 1
        ? BarChartRodStackItem(
            from,
            to,
            colour.withValues(alpha: 0.35),
            borderSide: BorderSide(color: colour, width: 1.5),
          )
        : BarChartRodStackItem(from, to, colour);
    final top = days.map((d) => d.air + d.smoked).reduce(max);
    final step = roundStep(top);
    final high = max(step, (top / step).ceil() * step);
    final gap = high * 2 / 150; // 2 px between the stacked parts
    return LayoutBuilder(
      builder: (context, box) {
        final width = min(22.0, (box.maxWidth - 36) / days.length - 2);
        return BarChart(
          BarChartData(
            maxY: high,
            titlesData: _titles(context, days, step),
            gridData: _grid(context, step),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipColor: (_) => scheme.inverseSurface,
                getTooltipItem: (_, i, _, _) => BarTooltipItem(
                  '${_dayName(days, i)}\n'
                  '${count(days[i].air)} from air\n'
                  '${_smoked(days[i])}',
                  TextStyle(color: scheme.onInverseSurface),
                ),
              ),
            ),
            barGroups: [
              for (final (i, d) in days.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: d.air + d.smoked,
                      width: max(2, width),
                      color: Colors.transparent,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                      rodStackItems: [
                        part(i, 0, d.air, colours.air),
                        if (d.smoked > gap)
                          part(
                            i,
                            d.air > 0 ? d.air + gap : 0,
                            d.air + d.smoked,
                            colours.smoked,
                          ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

const _unseen = Colors.transparent;

class _LineChart extends StatelessWidget {
  const _LineChart({
    required this.days,
    required this.value,
    required this.say,
    this.high,
  });
  final List<_Day> days;
  final double Function(_Day) value;

  /// A value in words.
  final String Function(double) say;

  /// The top of the scale, or null for what the values need.
  final double? high;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colour = seriesColours(context).air;
    final today = days.length - 1;
    FlSpot spot(int i) => FlSpot(i.toDouble(), value(days[i]));
    final most = days.map(value).reduce(max);
    final step = high == null ? roundStep(max(1, most)) : high! / 4;
    final top = high ?? max(1, (most / step).ceil()) * step;
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: top,
        minX: 0,
        maxX: max(1, days.length - 1).toDouble(),
        titlesData: _titles(context, days, step),
        gridData: _grid(context, step),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          getTouchedSpotIndicator: (line, spots) => [
            for (final _ in spots)
              line.color == _unseen
                  ? TouchedSpotIndicatorData(
                      FlLine(color: colour, strokeWidth: 2),
                      FlDotData(
                        getDotPainter: (_, _, _, _) =>
                            FlDotCirclePainter(radius: 6, color: colour),
                      ),
                    )
                  : null,
          ],
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (spots) => [
              for (final s in spots)
                s.bar.color == _unseen
                    ? LineTooltipItem(
                        '${_dayName(days, s.x.round())}\n'
                        '${say(s.y)}',
                        TextStyle(color: scheme.onInverseSurface),
                      )
                    : null,
            ],
          ),
        ),
        lineBarsData: [
          // Only this one answers to touch. The two lines that are drawn meet
          // at yesterday, and would each answer with a day of their own.
          LineChartBarData(
            spots: [for (var i = 0; i <= today; i++) spot(i)],
            color: _unseen,
            dotData: const FlDotData(show: false),
          ),
          LineChartBarData(
            spots: [for (var i = 0; i < today; i++) spot(i)],
            color: colour,
            barWidth: 2,
            dotData: const FlDotData(show: false),
          ),
          // Dashes and an open dot: today can still change.
          LineChartBarData(
            spots: [if (today > 0) spot(today - 1), spot(today)],
            color: colour,
            barWidth: 2,
            dashArray: const [4, 4],
            dotData: FlDotData(
              checkToShowDot: (spot, _) => spot.x == today,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 4,
                color: scheme.surface,
                strokeColor: colour,
                strokeWidth: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayTable extends StatelessWidget {
  const _DayTable({required this.days});
  final List<_Day> days;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      columnSpacing: 24,
      horizontalMargin: 0,
      columns: const [
        DataColumn(label: Text('Day')),
        DataColumn(label: Text('Air'), numeric: true),
        DataColumn(label: Text('Smoked'), numeric: true),
        DataColumn(label: Text('Years lost'), numeric: true),
        DataColumn(label: Text('Health'), numeric: true),
      ],
      rows: [
        for (final (i, d) in days.indexed.toList().reversed)
          DataRow(
            cells: [
              DataCell(Text(_dayName(days, i))),
              DataCell(Text(d.air.toStringAsFixed(1))),
              DataCell(
                Text('${d.guessed ? '≈ ' : ''}${d.smoked.toStringAsFixed(1)}'),
              ),
              DataCell(Text(d.yearsLost.toStringAsFixed(1))),
              DataCell(Text('${d.health.round()}')),
            ],
          ),
      ],
    ),
  );
}
