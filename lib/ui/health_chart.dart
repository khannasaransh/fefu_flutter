import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'trends_screen.dart' show axisNumber, labelSpace, roundStep;
import 'words.dart';

/// The years one lung loses, at the rate of each day.
class YearsLine {
  const YearsLine(this.name, this.years, this.colour, {this.imagined = false});
  final String name;
  final List<double> years;
  final Color colour;

  /// Dashed. A real line under it still shows when both are the same.
  final bool imagined;
}

/// The years several lungs lose, for lines that start on the same day.
class YearsChart extends StatelessWidget {
  const YearsChart({
    super.key,
    required this.lines,
    required this.days,
    required this.every,
    required this.dayName,
    this.axisName,
  });
  final List<YearsLine> lines;

  /// How many days the chart covers. A line may end sooner.
  final int days;

  /// Days from one label to the next.
  final int every;
  final String Function(int day) dayName;
  final String? axisName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall;
    final most = lines.expand((l) => l.years).reduce(max);
    final step = roundStep(max(1, most));
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: max(1, (most / step).ceil()) * step,
        minX: 0,
        maxX: days.toDouble(),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: scheme.outlineVariant, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: labelSpace(context, 36),
              interval: step,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(axisNumber(v), style: small, softWrap: false),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            axisNameSize: labelSpace(context, 16),
            axisNameWidget: axisName == null
                ? null
                : Text(axisName!, style: small),
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: labelSpace(context, 26),
              interval: every.toDouble(),
              maxIncluded: days % every == 0,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                fitInside: SideTitleFitInsideData.fromTitleMeta(
                  meta,
                  distanceFromEdge: 0,
                  // On the left there is room beside the chart.
                  enabled: v > meta.min,
                ),
                child: Text(dayName(v.round()), style: small, softWrap: false),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${lines[s.barIndex].name}: ${timeSpan(s.y)}',
                  TextStyle(color: scheme.onInverseSurface),
                ),
            ],
          ),
        ),
        lineBarsData: [
          for (final line in lines)
            LineChartBarData(
              spots: [
                for (final (i, h) in line.years.indexed)
                  FlSpot(i.toDouble(), h),
              ],
              color: line.colour,
              barWidth: 2,
              dashArray: line.imagined ? const [6, 5] : null,
              dotData: FlDotData(
                checkToShowDot: (spot, bar) => spot == bar.spots.last,
              ),
            ),
        ],
      ),
    );
  }
}
