import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_controller.dart';
import '../data/app_state.dart';
import 'memorial_screen.dart';
import 'theme.dart';
import 'words.dart';

const _shownDays = 30;

/// Checked for colour-blind safety and contrast on both surfaces.
({Color air, Color smoked}) seriesColours(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? (air: const Color(0xFF3987E5), smoked: const Color(0xFFD95926))
    : (air: const Color(0xFF2A78D6), smoked: const Color(0xFFEB6834));

typedef _Day = ({
  int day,
  double air,
  double smoked,
  double health,
  double lifespan,
});

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});
  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  var _table = false;

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appProvider).value;
    final lung = app?.lung;
    if (app == null || lung == null) return const Scaffold();
    final text = Theme.of(context).textTheme;
    final all = _daysOf(lung);
    final days = all.sublist(max(0, all.length - _shownDays));
    final colours = seriesColours(context);

    return Scaffold(
      body: PageBody(
        maxWidth: 760,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Trends', style: text.headlineMedium),
              TextButton(
                onPressed: () => setState(() => _table = !_table),
                child: Text(_table ? 'Show as charts' : 'Show as table'),
              ),
            ],
          ),
          Text('Last ${days.length == 1 ? 'day' : '${days.length} days'}'),
          const SizedBox(height: 20),
          if (_table)
            _DayTable(days: days)
          else ...[
            _Section(
              title: 'Cigarettes a day, smoked and breathed in',
              legend: [('From air', colours.air), ('Smoked', colours.smoked)],
              chart: _DoseChart(days: days),
            ),
            _Section(
              title: 'Health, out of 100',
              chart: _LineChart(
                days: days,
                value: (d) => d.health,
                low: 0,
                high: 100,
              ),
            ),
            _Section(
              title: 'Projected lifespan, in years',
              chart: _LineChart(days: days, value: (d) => d.lifespan),
            ),
          ],
          const SizedBox(height: 16),
          Text('Memorial wall', style: text.titleLarge),
          const SizedBox(height: 8),
          if (app.memorials.isEmpty)
            const Text('No lung has died yet. Keep it that way.')
          else
            for (final m in app.memorials)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${m.name}, reached ${m.age.toStringAsFixed(1)}'),
                subtitle: Text(
                  '${longDate(m.bornDay)} to ${longDate(m.diedDay)}\n'
                  '${causeOf(m)}',
                ),
                isThreeLine: true,
              ),
        ],
      ),
    );
  }
}

List<_Day> _daysOf(Lung lung) => [
  for (final (i, s) in lung.states.indexed)
    (
      day: lung.days[i].day,
      air: lung.days[i].airDose,
      smoked: lung.days[i].cigarettes,
      health: s.health,
      lifespan: s.projectedLifespan,
    ),
];

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.chart,
    this.legend = const [],
  });
  final String title;
  final Widget chart;
  final List<(String, Color)> legend;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        if (legend.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Legend(legend),
          ),
        const SizedBox(height: 16),
        SizedBox(height: 180, child: chart),
      ],
    ),
  );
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
            Text(label),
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
          child: Text(
            v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
            style: style,
            softWrap: false,
          ),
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

/// A round step that gives about four grid lines.
double _step(double range) {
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
    final top = days.map((d) => d.air + d.smoked).reduce(max);
    final step = _step(top);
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
                  '${shortDate(days[i].day)}\n'
                  '${days[i].air.toStringAsFixed(1)} from air\n'
                  '${days[i].smoked.toStringAsFixed(1)} smoked',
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
                        BarChartRodStackItem(0, d.air, colours.air),
                        if (d.smoked > gap)
                          BarChartRodStackItem(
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

class _LineChart extends StatelessWidget {
  const _LineChart({
    required this.days,
    required this.value,
    this.low,
    this.high,
  });
  final List<_Day> days;
  final double Function(_Day) value;
  final double? low;
  final double? high;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final values = days.map(value);
    final least = values.reduce(min), most = values.reduce(max);
    final step = low != null && high != null
        ? (high! - low!) / 4
        : _step(max(2, most - least));
    final bottom = low ?? ((least / step).floor() - 0.0) * step;
    final top = high ?? max(bottom + step, (most / step).ceil() * step);
    return LineChart(
      LineChartData(
        minY: bottom,
        maxY: top,
        minX: 0,
        maxX: max(1, days.length - 1).toDouble(),
        titlesData: _titles(context, days, step),
        gridData: _grid(context, step),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${shortDate(days[s.x.round()].day)}\n'
                  '${s.y.toStringAsFixed(1)}',
                  TextStyle(color: scheme.onInverseSurface),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (final (i, d) in days.indexed) FlSpot(i.toDouble(), value(d)),
            ],
            color: seriesColours(context).air,
            barWidth: 2,
            dotData: FlDotData(
              checkToShowDot: (spot, _) => spot.x == days.length - 1,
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
        DataColumn(label: Text('Health'), numeric: true),
        DataColumn(label: Text('Lifespan'), numeric: true),
      ],
      rows: [
        for (final d in days.reversed)
          DataRow(
            cells: [
              DataCell(Text(shortDate(d.day))),
              DataCell(Text(d.air.toStringAsFixed(1))),
              DataCell(Text(d.smoked.toStringAsFixed(1))),
              DataCell(Text('${d.health.round()}')),
              DataCell(Text(d.lifespan.toStringAsFixed(1))),
            ],
          ),
      ],
    ),
  );
}
