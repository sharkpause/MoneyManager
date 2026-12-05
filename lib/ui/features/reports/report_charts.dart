import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../domain/reports/category_rollup.dart';
import '../../../domain/reports/trend_report.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/motion_widgets.dart';

class InteractiveCategoryPieChart extends StatelessWidget {
  const InteractiveCategoryPieChart({
    super.key,
    required this.slices,
    required this.touchedIndex,
    required this.onTouchedIndexChanged,
    required this.onSliceTapped,
    required this.emptyMessage,
  });

  final List<CategorySlice> slices;
  final int? touchedIndex;
  final void Function(int? index) onTouchedIndexChanged;
  final void Function(CategorySlice slice) onSliceTapped;
  final String emptyMessage;

  void handlePieTouch(FlTouchEvent event, PieTouchResponse? response) {
    final touchedSection = response?.touchedSection;
    if (touchedSection == null || touchedSection.touchedSectionIndex < 0) {
      onTouchedIndexChanged(null);
      return;
    }

    final sectionIndex = touchedSection.touchedSectionIndex;
    if (sectionIndex >= slices.length) return;

    if (event is FlTapUpEvent) {
      onSliceTapped(slices[sectionIndex]);
      return;
    }
    onTouchedIndexChanged(sectionIndex);
  }

  @override
  Widget build(BuildContext context) {
    final Widget chartContent;
    if (slices.isEmpty) {
      chartContent = SizedBox(
        key: const ValueKey('pie-empty'),
        height: 220,
        child: Center(
          child: Text(
            emptyMessage,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      chartContent = SizedBox(
        key: const ValueKey('pie-active'),
        height: 240,
        child: PieChart(
          PieChartData(
            sectionsSpace: 2,
            centerSpaceRadius: 46,
            pieTouchData: PieTouchData(touchCallback: handlePieTouch),
            sections: [
              for (var index = 0; index < slices.length; index++)
                buildSection(context, slices[index], index),
            ],
          ),
          duration: AppMotion.standardDuration,
          curve: AppMotion.curve,
        ),
      );
    }

    return SmoothSectionSwitcher(child: chartContent);
  }

  PieChartSectionData buildSection(
    BuildContext context,
    CategorySlice slice,
    int index,
  ) {
    final isTouched = index == touchedIndex;
    final paletteColor =
        AppTheme.chartPalette[index % AppTheme.chartPalette.length];
    final showTitle = slice.sharePercent >= 7.0;

    return PieChartSectionData(
      color: paletteColor,
      value: slice.amountRp.toDouble(),
      radius: isTouched ? 64 : 56,
      title: showTitle ? '${slice.sharePercent.toStringAsFixed(0)}%' : '',
      titleStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
    );
  }
}

class MonthlyCashFlowBarChart extends StatelessWidget {
  const MonthlyCashFlowBarChart({
    super.key,
    required this.points,
  });

  final List<TrendPoint> points;

  String formatCompactAxis(double value) {
    final rounded = value.round();
    if (rounded >= 1000000) {
      return '${(rounded / 1000000).toStringAsFixed(1)}M';
    }
    if (rounded >= 1000) {
      return '${(rounded / 1000).round()}k';
    }
    return rounded.toString();
  }

  String formatBucketLabel(TrendPoint point) {
    final date = DateTime.fromMillisecondsSinceEpoch(point.range.startMilliseconds);
    return '${date.month}/${date.year % 100}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var maxAmount = 0;
    for (final point in points) {
      maxAmount = math.max(maxAmount, point.inflowsRp);
      maxAmount = math.max(maxAmount, point.outflowsRp);
      if (point.categoryAmountRp != null) {
        maxAmount = math.max(maxAmount, point.categoryAmountRp!);
      }
    }
    final safeMaxY = maxAmount <= 0 ? 100000.0 : maxAmount * 1.2;
    final interval = safeMaxY / 4;

    return SizedBox(
      height: 240,
      child: BarChart(
        BarChartData(
          maxY: safeMaxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                return BarTooltipItem(
                  RupiahFormatter.format(rod.toY.round()),
                  TextStyle(color: theme.colorScheme.onInverseSurface),
                );
              },
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: theme.colorScheme.outlineVariant,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                interval: interval,
                getTitlesWidget: (value, meta) => Text(
                  formatCompactAxis(value),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= points.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      formatBucketLabel(points[index]),
                      style: theme.textTheme.labelSmall,
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var index = 0; index < points.length; index++)
              BarChartGroupData(
                x: index,
                barsSpace: 4,
                barRods: [
                  BarChartRodData(
                    toY: points[index].inflowsRp.toDouble(),
                    color: AppTheme.chartPalette[1],
                    width: 10,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                  BarChartRodData(
                    toY: points[index].outflowsRp.toDouble(),
                    color: AppTheme.chartPalette[0],
                    width: 10,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                  if (points[index].categoryAmountRp != null)
                    BarChartRodData(
                      toY: points[index].categoryAmountRp!.toDouble(),
                      color: AppTheme.chartPalette[4],
                      width: 10,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                ],
              ),
          ],
        ),
        duration: AppMotion.standardDuration,
        curve: AppMotion.curve,
      ),
    );
  }
}

class NetWorthLineChart extends StatelessWidget {
  const NetWorthLineChart({
    super.key,
    required this.points,
  });

  final List<TrendPoint> points;

  String formatCompactAxis(double value) {
    final rounded = value.round();
    if (rounded.abs() >= 1000000) {
      return '${(rounded / 1000000).toStringAsFixed(1)}M';
    }
    if (rounded.abs() >= 1000) {
      return '${(rounded / 1000).round()}k';
    }
    return rounded.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (points.isEmpty) {
      return const SizedBox(height: 220);
    }

    var minValue = points.first.projectedNetWorthRp;
    var maxValue = points.first.currentNetWorthRp;
    for (final point in points) {
      minValue = math.min(minValue, point.currentNetWorthRp);
      minValue = math.min(minValue, point.projectedNetWorthRp);
      maxValue = math.max(maxValue, point.currentNetWorthRp);
      maxValue = math.max(maxValue, point.projectedNetWorthRp);
    }

    final span = (maxValue - minValue).abs();
    final padding = span == 0 ? 100000.0 : span * 0.2;
    final safeMinY = minValue - padding;
    final safeMaxY = maxValue + padding;
    final interval = (safeMaxY - safeMinY) / 4;

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minY: safeMinY,
          maxY: safeMaxY,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval > 0 ? interval : 100000,
            getDrawingHorizontalLine: (value) => FlLine(
              color: theme.colorScheme.outlineVariant,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 52,
                interval: interval > 0 ? interval : 100000,
                getTitlesWidget: (value, meta) => Text(
                  formatCompactAxis(value),
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= points.length) {
                    return const SizedBox.shrink();
                  }
                  final date = DateTime.fromMillisecondsSinceEpoch(
                    points[index].range.startMilliseconds,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${date.month}/${date.year % 100}',
                      style: theme.textTheme.labelSmall,
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var index = 0; index < points.length; index++)
                  FlSpot(
                    index.toDouble(),
                    points[index].currentNetWorthRp.toDouble(),
                  ),
              ],
              color: AppTheme.chartPalette[0],
              barWidth: 2.5,
              isCurved: true,
              preventCurveOverShooting: true,
              dotData: const FlDotData(show: true),
            ),
            LineChartBarData(
              spots: [
                for (var index = 0; index < points.length; index++)
                  FlSpot(
                    index.toDouble(),
                    points[index].projectedNetWorthRp.toDouble(),
                  ),
              ],
              color: AppTheme.chartPalette[2],
              barWidth: 2,
              dashArray: [6, 4],
              isCurved: true,
              preventCurveOverShooting: true,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
        duration: AppMotion.standardDuration,
        curve: AppMotion.curve,
      ),
    );
  }
}
