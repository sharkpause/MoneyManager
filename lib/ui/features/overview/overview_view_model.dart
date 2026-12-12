import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/result/result.dart';
import '../../../domain/entities/asset.dart';
import '../../../domain/entities/budget.dart';
import '../../../domain/entities/financial_event.dart';
import '../../../domain/entities/ledger_data.dart';
import '../../../domain/reports/budget_calculator.dart';
import '../../../domain/reports/open_obligations_report.dart';
import '../../../domain/reports/period_flow_report.dart';
import '../../../domain/reports/period_resolver.dart';
import '../../../domain/reports/snapshot_projector.dart';
import '../../../domain/repositories/ledger_repository.dart';

class OverviewViewModel extends ChangeNotifier {
  OverviewViewModel({
    required this.ledgerRepository,
    DateTime Function()? nowProvider,
    Uuid? uuidGenerator,
    int Function()? clockMilliseconds,
  })  : nowProvider = nowProvider ?? DateTime.now,
        uuidGenerator = uuidGenerator ?? const Uuid(),
        clockMilliseconds = clockMilliseconds ?? defaultClockMilliseconds {
    subscription = ledgerRepository.watchLedgerData().listen(
          applyLedgerData,
          onError: handleLedgerError,
        );
  }

  static int defaultClockMilliseconds() => DateTime.now().millisecondsSinceEpoch;

  final LedgerRepository ledgerRepository;
  final DateTime Function() nowProvider;
  final Uuid uuidGenerator;
  final int Function() clockMilliseconds;
  StreamSubscription<LedgerData>? subscription;

  bool isLoading = true;
  String? errorMessage;
  LedgerData ledger = LedgerData.empty();
  PeriodFlowReport monthlyFlow = PeriodFlowReportBuilder.build(
    LedgerData.empty(),
    DateRange.month(DateTime.now().year, DateTime.now().month),
  );
  int currentNetWorthRp = 0;
  int projectedNetWorthRp = 0;
  int monthlyIncomeRp = 0;
  int monthlySpendingRp = 0;
  double? monthlySpendToIncomePercent;
  List<({Asset asset, int balanceRp})> accounts = const [];
  List<({Asset asset, int balanceRp})> investments = const [];
  int totalOwedToMeRp = 0;
  int totalOwedByMeRp = 0;
  List<FinancialEvent> recentEvents = const [];
  List<DailyBudgetStatus> dailyBudgets = const [];
  int daysLeftInMonth = 1;

  String generateID() => uuidGenerator.v4();

  int currentMonthSpentForCategory(String? categoryID) {
    return BudgetCalculator.spentForCategory(
      monthlyFlow: monthlyFlow,
      categoryID: categoryID,
      categoriesByID: ledger.allCategoriesByID,
    );
  }

  Future<Result<Budget>> saveBudget(Budget budget) {
    return ledgerRepository.saveBudget(budget);
  }

  Future<Result<void>> deleteBudget(String budgetID) {
    return ledgerRepository.softDeleteBudget(
      budgetID,
      deletedAtMilliseconds: clockMilliseconds(),
    );
  }

  Future<void> refresh() async {
    try {
      final fetchedLedger = await ledgerRepository.getLedgerData();
      applyLedgerData(fetchedLedger);
    } catch (error) {
      handleLedgerError(error);
    }
  }

  void handleLedgerError(Object error) {
    isLoading = false;
    errorMessage = error.toString();
    notifyListeners();
  }

  void applyLedgerData(LedgerData updatedLedger) {
    final currentTimestamp = nowProvider();
    final currentMonth =
        DateRange.month(currentTimestamp.year, currentTimestamp.month);
    final snapshot = SnapshotProjector.project(updatedLedger);
    final computedMonthlyFlow =
        PeriodFlowReportBuilder.build(updatedLedger, currentMonth);
    final obligationsReport = OpenObligationsReportBuilder.build(updatedLedger);

    final accountEntries = <({Asset asset, int balanceRp})>[];
    final investmentEntries = <({Asset asset, int balanceRp})>[];
    for (final asset in updatedLedger.assets) {
      if (asset.isArchived) continue;
      final balanceRp = snapshot.assetBalancesRp[asset.id] ?? 0;
      final entry = (asset: asset, balanceRp: balanceRp);
      switch (asset.type) {
        case AssetType.account:
          accountEntries.add(entry);
        case AssetType.investment:
          investmentEntries.add(entry);
      }
    }

    final sortedEvents = List<FinancialEvent>.of(updatedLedger.events)
      ..sort((firstEvent, secondEvent) =>
          secondEvent.occurredAt.compareTo(firstEvent.occurredAt));

    ledger = updatedLedger;
    monthlyFlow = computedMonthlyFlow;
    daysLeftInMonth = BudgetCalculator.daysLeftIncludingToday(currentTimestamp);
    dailyBudgets = BudgetCalculator.calculate(
      updatedLedger,
      now: currentTimestamp,
      precomputedMonthlyFlow: computedMonthlyFlow,
    );
    isLoading = false;
    errorMessage = null;
    currentNetWorthRp = snapshot.currentNetWorthRp;
    projectedNetWorthRp = snapshot.projectedNetWorthRp;
    monthlyIncomeRp = computedMonthlyFlow.totalInflowsRp;
    monthlySpendingRp = computedMonthlyFlow.totalOutflowsRp;
    monthlySpendToIncomePercent = computedMonthlyFlow.spendToIncomePercent;
    accounts = List.unmodifiable(accountEntries);
    investments = List.unmodifiable(investmentEntries);
    totalOwedToMeRp = obligationsReport.totalOwedToMeRp;
    totalOwedByMeRp = obligationsReport.totalOwedByMeRp;
    recentEvents = List.unmodifiable(sortedEvents.take(10));
    notifyListeners();
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }
}
