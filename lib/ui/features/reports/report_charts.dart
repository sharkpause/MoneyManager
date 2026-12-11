import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/formatters/rupiah_formatter.dart';
import '../../../domain/reports/category_rollup.dart';
import '../../../domain/reports/trend_report.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/motion_widgets.dart';

String formatCompactRupiahAxis(double value) {
  final rounded = value.round();
  final absoluteValue = rounded.abs();
  final signPrefix = rounded < 0 ? '-' : '';
  if (absoluteValue >= 1000000000) {
    final billions = absoluteValue / 1000000000;
    final formatted = billions >= 10
        ? billions.toStringAsFixed(0)
        : billions.toStringAsFixed(1);
    return '${signPrefix}Rp ${formatted}M';
  }
  if (absoluteValue >= 1000000) {
    final millions = absoluteValue / 1000000;
    final formatted = millions >= 10
        ? millions.toStringAsFixed(0)
        : millions.toStringAsFixed(1);
    return '${signPrefix}Rp ${formatted}jt';
  }
  if (absoluteValue >= 1000) {
    return '${signPrefix}Rp ${(absoluteValue / 1000).round()}rb';
  }
  return '${signPrefix}Rp $absoluteValue';
}

String formatTrendBucketLabel(TrendPoint point) {
  final date =
      DateTime.fromMillisecondsSinceEpoch(point.range.startMilliseconds);
  return '${date.month}/${date.year % 100}';
}

Widget buildEmptyAxisTitle(double value, TitleMeta meta) {
  return const SizedBox.shrink();
}

FlGridData buildTrendGridData(ThemeData theme, double horizontalInterval) {
  return FlGridData(
    show: true,
    drawVerticalLine: false,
    horizontalInterval: horizontalInterval > 0 ? horizontalInterval : 100000,
    getDrawingHorizontalLine: (value) => FlLine(
      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
      strokeWidth: 1,
    ),
  );
}

FlTitlesData buildTrendTitlesData({
  required ThemeData theme,
  required List<TrendPoint> points,
  required double leftInterval,
  required double rightReservedSize,
  bool hideMinLeftLabel = false,
  double? bottomInterval,
  bool requireExactBottomTick = false,
}) {
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: rightReservedSize,
        getTitlesWidget: buildEmptyAxisTitle,
      ),
    ),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 64,
        interval: leftInterval > 0 ? leftInterval : 100000,
        getTitlesWidget: (value, meta) {
          if (value == meta.max || (hideMinLeftLabel && value == meta.min)) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(
              formatCompactRupiahAxis(value),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 28,
        interval: bottomInterval,
        getTitlesWidget: (value, meta) {
          final index = value.round();
          if ((requireExactBottomTick && (value - index).abs() > 0.01) ||
              index < 0 ||
              index >= points.length) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              formatTrendBucketLabel(points[index]),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        },
      ),
    ),
  );
}

class ChartZoomToolbar extends StatelessWidget {
  const ChartZoomToolbar({
    super.key,
    required this.scale,
    required this.legendItems,
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onResetZoom,
  });

  final double scale;
  final List<({Color color, String label, bool dashed})> legendItems;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;
  final VoidCallback onResetZoom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isZoomed = scale > 1.05;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final item in legendItems)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: item.dashed ? 14 : 10,
                    height: item.dashed ? 3 : 10,
                    decoration: BoxDecoration(
                      color: item.color,
                      borderRadius: BorderRadius.circular(item.dashed ? 2 : 5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    item.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedOpacity(
              duration: AppMotion.shortDuration,
              curve: AppMotion.curve,
              opacity: isZoomed ? 1.0 : 0.0,
              child: IgnorePointer(
                ignoring: !isZoomed,
                child: TextButton(
                  onPressed: onResetZoom,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text('Reset (${scale.toStringAsFixed(1)}x)'),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Zoom out',
              visualDensity: VisualDensity.compact,
              onPressed: scale > 1.01 ? onZoomOut : null,
              icon: const Icon(Icons.zoom_out, size: 18),
            ),
            IconButton(
              tooltip: 'Zoom in (or pinch chart)',
              visualDensity: VisualDensity.compact,
              onPressed: scale < 5.9 ? onZoomIn : null,
              icon: const Icon(Icons.zoom_in, size: 18),
            ),
          ],
        ),
      ],
    );
  }
}

class ZoomableTrendChartFrame extends StatefulWidget {
  const ZoomableTrendChartFrame({
    super.key,
    required this.legendItems,
    required this.chartHeight,
    required this.chartBuilder,
  });

  final List<({Color color, String label, bool dashed})> legendItems;
  final double chartHeight;
  final Widget Function(
    BuildContext context,
    FlTransformationConfig transformationConfig,
  ) chartBuilder;

  @override
  State<ZoomableTrendChartFrame> createState() => ZoomableTrendChartFrameState();
}

class ZoomableTrendChartFrameState extends State<ZoomableTrendChartFrame> {
  final TransformationController transformationController =
      TransformationController();
  double currentScale = 1.0;

  @override
  void initState() {
    super.initState();
    transformationController.addListener(handleTransformationChanged);
  }

  @override
  void dispose() {
    transformationController.removeListener(handleTransformationChanged);
    transformationController.dispose();
    super.dispose();
  }

  void handleTransformationChanged() {
    final nextScale = transformationController.value.getMaxScaleOnAxis();
    if ((nextScale - currentScale).abs() > 0.02) {
      setState(() => currentScale = nextScale);
    }
  }

  void updateHorizontalScale(double targetScale) {
    final clampedScale = targetScale.clamp(1.0, 6.0);
    if (clampedScale <= 1.01) {
      transformationController.value = Matrix4.identity();
      return;
    }
    final nextMatrix = Matrix4.identity();
    nextMatrix.setEntry(0, 0, clampedScale);
    transformationController.value = nextMatrix;
  }

  void handleZoomIn() => updateHorizontalScale(currentScale * 1.4);

  void handleZoomOut() => updateHorizontalScale(currentScale / 1.4);

  void handleResetZoom() => transformationController.value = Matrix4.identity();

  @override
  Widget build(BuildContext context) {
    final transformationConfig = FlTransformationConfig(
      scaleAxis: FlScaleAxis.horizontal,
      minScale: 1.0,
      maxScale: 6.0,
      panEnabled: true,
      scaleEnabled: true,
      trackpadScrollCausesScale: true,
      transformationController: transformationController,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChartZoomToolbar(
          scale: currentScale,
          legendItems: widget.legendItems,
          onZoomOut: handleZoomOut,
          onZoomIn: handleZoomIn,
          onResetZoom: handleResetZoom,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.chartHeight,
          child: widget.chartBuilder(context, transformationConfig),
        ),
      ],
    );
  }
}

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

  String seriesLabelForRod(int rodIndex) {
    return switch (rodIndex) {
      0 => 'Inflows',
      1 => 'Outflows',
      _ => 'Category',
    };
  }

  BarTooltipItem buildBarTooltip(
    BuildContext context,
    BarChartGroupData group,
    int groupIndex,
    BarChartRodData rod,
    int rodIndex,
  ) {
    final theme = Theme.of(context);
    final bucketLabel = groupIndex >= 0 && groupIndex < points.length
        ? formatTrendBucketLabel(points[groupIndex])
        : '';
    final seriesLabel = seriesLabelForRod(rodIndex);
    return BarTooltipItem(
      '$bucketLabel • $seriesLabel\n',
      theme.textTheme.labelSmall!.copyWith(
        color: theme.colorScheme.onInverseSurface.withValues(alpha: 0.8),
      ),
      children: [
        TextSpan(
          text: RupiahFormatter.format(rod.toY.round()),
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onInverseSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var maxAmount = 0;
    var hasCategorySeries = false;
    for (final point in points) {
      maxAmount = math.max(maxAmount, point.inflowsRp);
      maxAmount = math.max(maxAmount, point.outflowsRp);
      if (point.categoryAmountRp != null) {
        hasCategorySeries = true;
        maxAmount = math.max(maxAmount, point.categoryAmountRp!);
      }
    }
    final safeMaxY = maxAmount <= 0 ? 100000.0 : maxAmount * 1.25;
    final interval = safeMaxY / 4;

    final legendItems = <({Color color, String label, bool dashed})>[
      (color: AppTheme.chartPalette[1], label: 'Inflows', dashed: false),
      (color: AppTheme.chartPalette[0], label: 'Outflows', dashed: false),
      if (hasCategorySeries)
        (color: AppTheme.chartPalette[4], label: 'Category', dashed: false),
    ];

    return ZoomableTrendChartFrame(
      legendItems: legendItems,
      chartHeight: 240,
      chartBuilder: (frameContext, transformationConfig) => BarChart(
        BarChartData(
          minY: 0,
          maxY: safeMaxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 200,
              tooltipBorderRadius: BorderRadius.circular(10),
              getTooltipColor: (group) => theme.colorScheme.inverseSurface,
              getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                  buildBarTooltip(context, group, groupIndex, rod, rodIndex),
            ),
          ),
          gridData: buildTrendGridData(theme, interval),
          borderData: FlBorderData(show: false),
          titlesData: buildTrendTitlesData(
            theme: theme,
            points: points,
            leftInterval: interval,
            rightReservedSize: 12,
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
        transformationConfig: transformationConfig,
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

  List<LineTooltipItem?> buildLineTooltips(
    BuildContext context,
    List<LineBarSpot> touchedSpots,
  ) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onInverseSurface;
    return [
      for (var spotIndex = 0; spotIndex < touchedSpots.length; spotIndex++)
        buildSingleLineTooltip(
          theme,
          textColor,
          touchedSpots[spotIndex],
          includeHeader: spotIndex == 0,
        ),
    ];
  }

  LineTooltipItem buildSingleLineTooltip(
    ThemeData theme,
    Color textColor,
    LineBarSpot touchedSpot, {
    required bool includeHeader,
  }) {
    final pointIndex = touchedSpot.x.round();
    final bucketHeader = includeHeader &&
            pointIndex >= 0 &&
            pointIndex < points.length
        ? '${formatTrendBucketLabel(points[pointIndex])}\n'
        : '';
    final seriesLabel =
        touchedSpot.barIndex == 0 ? 'Current' : 'Projected';
    return LineTooltipItem(
      bucketHeader,
      theme.textTheme.labelSmall!.copyWith(
        color: textColor.withValues(alpha: 0.78),
      ),
      textAlign: TextAlign.left,
      children: [
        TextSpan(
          text: '$seriesLabel: ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: textColor.withValues(alpha: 0.85),
          ),
        ),
        TextSpan(
          text: RupiahFormatter.format(touchedSpot.y.round()),
          style: theme.textTheme.labelMedium?.copyWith(
            color: textColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox(height: 220);
    }

    final theme = Theme.of(context);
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

    final legendItems = <({Color color, String label, bool dashed})>[
      (color: AppTheme.chartPalette[0], label: 'Current', dashed: false),
      (color: AppTheme.chartPalette[2], label: 'Projected', dashed: true),
    ];

    return ZoomableTrendChartFrame(
      legendItems: legendItems,
      chartHeight: 230,
      chartBuilder: (frameContext, transformationConfig) => LineChart(
        LineChartData(
          minY: safeMinY,
          maxY: safeMaxY,
          clipData: const FlClipData.all(),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 230,
              tooltipBorderRadius: BorderRadius.circular(10),
              getTooltipColor: (spot) => theme.colorScheme.inverseSurface,
              getTooltipItems: (touchedSpots) =>
                  buildLineTooltips(context, touchedSpots),
            ),
          ),
          gridData: buildTrendGridData(theme, interval),
          borderData: FlBorderData(show: false),
          titlesData: buildTrendTitlesData(
            theme: theme,
            points: points,
            leftInterval: interval,
            rightReservedSize: 22,
            hideMinLeftLabel: true,
            bottomInterval: 1,
            requireExactBottomTick: true,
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
        transformationConfig: transformationConfig,
        duration: AppMotion.standardDuration,
        curve: AppMotion.curve,
      ),
    );
  }
}

class MonthlyNetFlowBarChart extends StatelessWidget {
  const MonthlyNetFlowBarChart({
    super.key,
    required this.points,
  });

  final List<TrendPoint> points;

  BarTooltipItem buildNetFlowTooltip(
    BuildContext context,
    BarChartGroupData group,
    int groupIndex,
    BarChartRodData rod,
    int rodIndex,
  ) {
    final theme = Theme.of(context);
    final bucketLabel = groupIndex >= 0 && groupIndex < points.length
        ? formatTrendBucketLabel(points[groupIndex])
        : '';
    final netFlowRp = rod.toY.round();
    final formattedAmount = netFlowRp > 0
        ? '+${RupiahFormatter.format(netFlowRp)}'
        : RupiahFormatter.format(netFlowRp);
    return BarTooltipItem(
      '$bucketLabel • Net Flow\n',
      theme.textTheme.labelSmall!.copyWith(
        color: theme.colorScheme.onInverseSurface.withValues(alpha: 0.8),
      ),
      children: [
        TextSpan(
          text: formattedAmount,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onInverseSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var minNetFlow = 0;
    var maxNetFlow = 0;
    for (final point in points) {
      minNetFlow = math.min(minNetFlow, point.netFlowRp);
      maxNetFlow = math.max(maxNetFlow, point.netFlowRp);
    }

    final span = maxNetFlow - minNetFlow;
    final padding = span <= 0 ? 50000.0 : span * 0.2;
    final safeMinY = minNetFlow < 0 ? minNetFlow - padding : (span <= 0 ? -50000.0 : 0.0);
    final safeMaxY = maxNetFlow > 0 ? maxNetFlow + padding : 50000.0;
    final interval = (safeMaxY - safeMinY) / 4;

    final legendItems = <({Color color, String label, bool dashed})>[
      (color: AppTheme.chartPalette[1], label: 'Surplus (+)', dashed: false),
      (color: AppTheme.chartPalette[5], label: 'Deficit (−)', dashed: false),
    ];

    return ZoomableTrendChartFrame(
      legendItems: legendItems,
      chartHeight: 230,
      chartBuilder: (frameContext, transformationConfig) => BarChart(
        BarChartData(
          minY: safeMinY,
          maxY: safeMaxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              maxContentWidth: 200,
              tooltipBorderRadius: BorderRadius.circular(10),
              getTooltipColor: (group) => theme.colorScheme.inverseSurface,
              getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                  buildNetFlowTooltip(context, group, groupIndex, rod, rodIndex),
            ),
          ),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(
                y: 0,
                color: theme.colorScheme.outlineVariant,
                strokeWidth: 1.25,
              ),
            ],
          ),
          gridData: buildTrendGridData(theme, interval),
          borderData: FlBorderData(show: false),
          titlesData: buildTrendTitlesData(
            theme: theme,
            points: points,
            leftInterval: interval,
            rightReservedSize: 12,
            hideMinLeftLabel: safeMinY < 0,
          ),
          barGroups: [
            for (var index = 0; index < points.length; index++)
              BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    fromY: 0,
                    toY: points[index].netFlowRp.toDouble(),
                    color: points[index].netFlowRp >= 0
                        ? AppTheme.chartPalette[1]
                        : AppTheme.chartPalette[5],
                    width: 14,
                    borderRadius: points[index].netFlowRp >= 0
                        ? const BorderRadius.vertical(top: Radius.circular(4))
                        : const BorderRadius.vertical(bottom: Radius.circular(4)),
                  ),
                ],
              ),
          ],
        ),
        transformationConfig: transformationConfig,
        duration: AppMotion.standardDuration,
        curve: AppMotion.curve,
      ),
    );
  }
}
