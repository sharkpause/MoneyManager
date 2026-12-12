import '../entities/budget.dart';
import '../entities/category.dart';
import '../entities/ledger_data.dart';
import 'period_flow_report.dart';
import 'period_resolver.dart';
import 'trend_report.dart';

class DailyBudgetStatus {
  const DailyBudgetStatus({
    required this.budget,
    required this.displayName,
    required this.scopeLabel,
    required this.monthlyLimitRp,
    required this.spentThisMonthRp,
    required this.remainingRp,
    required this.daysInMonth,
    required this.daysLeftIncludingToday,
    required this.dailyAllowanceRp,
  });

  final Budget budget;
  final String displayName;
  final String scopeLabel;
  final int monthlyLimitRp;
  final int spentThisMonthRp;
  final int remainingRp;
  final int daysInMonth;
  final int daysLeftIncludingToday;
  final int dailyAllowanceRp;

  bool get isOverBudget => remainingRp < 0;

  int get overBudgetRp => remainingRp < 0 ? -remainingRp : 0;

  double get usedFraction =>
      monthlyLimitRp > 0 ? (spentThisMonthRp / monthlyLimitRp).clamp(0.0, 1.0) : 0.0;
}

abstract final class BudgetCalculator {
  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  static int daysLeftIncludingToday(DateTime now) {
    final totalDays = daysInMonth(now.year, now.month);
    return (totalDays - now.day + 1).clamp(1, totalDays);
  }

  static String resolveCategoryPath(
    String categoryID,
    Map<String, Category> categoriesByID,
  ) {
    final segments = <String>[];
    final visitedIDs = <String>{};
    var cursor = categoriesByID[categoryID];
    while (cursor != null && visitedIDs.add(cursor.id)) {
      segments.add(cursor.name);
      final parentID = cursor.parentID;
      cursor = parentID == null ? null : categoriesByID[parentID];
    }
    return segments.isEmpty ? 'Unknown category' : segments.reversed.join(' → ');
  }

  static int spentForCategory({
    required PeriodFlowReport monthlyFlow,
    required String? categoryID,
    required Map<String, Category> categoriesByID,
  }) {
    if (categoryID == null) {
      return monthlyFlow.totalOutflowsRp;
    }
    var spentRp = 0;
    for (final item in monthlyFlow.outflowItems) {
      if (TrendReportBuilder.belongsToCategory(
        item.categoryID,
        categoryID,
        categoriesByID,
      )) {
        spentRp += item.amountRp;
      }
    }
    return spentRp;
  }

  static List<DailyBudgetStatus> calculate(
    LedgerData ledger, {
    required DateTime now,
    PeriodFlowReport? precomputedMonthlyFlow,
  }) {
    final monthlyFlow = precomputedMonthlyFlow ??
        PeriodFlowReportBuilder.build(
          ledger,
          DateRange.month(now.year, now.month),
        );
    final totalDays = daysInMonth(now.year, now.month);
    final daysLeft = (totalDays - now.day + 1).clamp(1, totalDays);

    final statuses = <DailyBudgetStatus>[];
    for (final budget in ledger.budgets) {
      final spentRp = spentForCategory(
        monthlyFlow: monthlyFlow,
        categoryID: budget.categoryID,
        categoriesByID: ledger.allCategoriesByID,
      );
      final remainingRp = budget.monthlyLimitRp - spentRp;
      final dailyAllowanceRp = remainingRp > 0 ? remainingRp ~/ daysLeft : 0;

      final String scopeLabel;
      final String fallbackName;
      if (budget.categoryID == null) {
        scopeLabel = 'All Monthly Spending';
        fallbackName = 'All Monthly Spending';
      } else {
        scopeLabel = resolveCategoryPath(
          budget.categoryID!,
          ledger.allCategoriesByID,
        );
        fallbackName = ledger.allCategoriesByID[budget.categoryID!]?.name ??
            scopeLabel;
      }

      final trimmedName = budget.name.trim();
      final displayName = trimmedName.isNotEmpty ? trimmedName : fallbackName;

      statuses.add(
        DailyBudgetStatus(
          budget: budget,
          displayName: displayName,
          scopeLabel: scopeLabel,
          monthlyLimitRp: budget.monthlyLimitRp,
          spentThisMonthRp: spentRp,
          remainingRp: remainingRp,
          daysInMonth: totalDays,
          daysLeftIncludingToday: daysLeft,
          dailyAllowanceRp: dailyAllowanceRp,
        ),
      );
    }

    return List.unmodifiable(statuses);
  }
}
