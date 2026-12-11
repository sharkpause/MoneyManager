import '../entities/category.dart';
import '../entities/ledger_data.dart';
import 'period_flow_report.dart';
import 'period_resolver.dart';
import 'report_lens.dart';
import 'snapshot_projector.dart';

class TrendPoint {
  const TrendPoint({
    required this.range,
    required this.inflowsRp,
    required this.outflowsRp,
    required this.netFlowRp,
    required this.spendToIncomePercent,
    required this.categoryAmountRp,
    required this.currentNetWorthRp,
    required this.projectedNetWorthRp,
  });

  final DateRange range;
  final int inflowsRp;
  final int outflowsRp;
  final int netFlowRp;
  final double? spendToIncomePercent;
  final int? categoryAmountRp;
  final int currentNetWorthRp;
  final int projectedNetWorthRp;
}

class TrendReport {
  const TrendReport({
    required this.lens,
    required this.filterCategoryID,
    required this.points,
  });

  final ReportLens lens;
  final String? filterCategoryID;
  final List<TrendPoint> points;
}

abstract final class TrendReportBuilder {
  static TrendReport build(
    LedgerData ledger,
    List<DateRange> buckets, {
    ReportLens lens = const ReportLens(),
    String? filterCategoryID,
  }) {
    final points = <TrendPoint>[];

    for (final bucket in buckets) {
      final flowReport = PeriodFlowReportBuilder.build(
        ledger,
        bucket,
        lens: lens,
      );
      final snapshotAtBucketEnd = SnapshotProjector.project(
        ledger,
        atMilliseconds: bucket.endMilliseconds > bucket.startMilliseconds
            ? bucket.endMilliseconds - 1
            : bucket.startMilliseconds,
      );

      int? categoryAmountRp;
      if (filterCategoryID != null) {
        var matchedTotalRp = 0;
        for (final item in flowReport.outflowItems) {
          if (belongsToCategory(
            item.categoryID,
            filterCategoryID,
            ledger.allCategoriesByID,
          )) {
            matchedTotalRp += item.amountRp;
          }
        }
        for (final item in flowReport.inflowItems) {
          if (belongsToCategory(
            item.categoryID,
            filterCategoryID,
            ledger.allCategoriesByID,
          )) {
            matchedTotalRp += item.amountRp;
          }
        }
        categoryAmountRp = matchedTotalRp;
      }

      points.add(
        TrendPoint(
          range: bucket,
          inflowsRp: flowReport.totalInflowsRp,
          outflowsRp: flowReport.totalOutflowsRp,
          netFlowRp: flowReport.netFlowRp,
          spendToIncomePercent: flowReport.spendToIncomePercent,
          categoryAmountRp: categoryAmountRp,
          currentNetWorthRp: snapshotAtBucketEnd.currentNetWorthRp,
          projectedNetWorthRp: snapshotAtBucketEnd.projectedNetWorthRp,
        ),
      );
    }

    return TrendReport(
      lens: lens,
      filterCategoryID: filterCategoryID,
      points: List.unmodifiable(points),
    );
  }

  static bool belongsToCategory(
    String? candidateID,
    String targetCategoryID,
    Map<String, Category> categoriesByID,
  ) {
    if (candidateID == null) return false;
    final visitedIDs = <String>{};
    var cursor = categoriesByID[candidateID];
    while (cursor != null) {
      if (cursor.id == targetCategoryID) return true;
      if (!visitedIDs.add(cursor.id)) return false;
      final parentID = cursor.parentID;
      if (parentID == null) return false;
      cursor = categoriesByID[parentID];
    }
    return false;
  }
}
