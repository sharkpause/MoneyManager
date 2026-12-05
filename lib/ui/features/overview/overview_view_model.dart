import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/entities/asset.dart';
import '../../../domain/entities/financial_event.dart';
import '../../../domain/entities/ledger_data.dart';
import '../../../domain/reports/open_obligations_report.dart';
import '../../../domain/reports/period_flow_report.dart';
import '../../../domain/reports/period_resolver.dart';
import '../../../domain/reports/snapshot_projector.dart';
import '../../../domain/repositories/ledger_repository.dart';

class OverviewViewModel extends ChangeNotifier {
  OverviewViewModel({
    required this.ledgerRepository,
    DateTime Function()? nowProvider,
  }) : nowProvider = nowProvider ?? DateTime.now {
    subscription = ledgerRepository.watchLedgerData().listen(
          applyLedgerData,
          onError: handleLedgerError,
        );
  }

  final LedgerRepository ledgerRepository;
  final DateTime Function() nowProvider;
  StreamSubscription<LedgerData>? subscription;

  bool isLoading = true;
  String? errorMessage;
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

  Future<void> refresh() async {
    try {
      final ledger = await ledgerRepository.getLedgerData();
      applyLedgerData(ledger);
    } catch (error) {
      handleLedgerError(error);
    }
  }

  void handleLedgerError(Object error) {
    isLoading = false;
    errorMessage = error.toString();
    notifyListeners();
  }

  void applyLedgerData(LedgerData ledger) {
    final currentTimestamp = nowProvider();
    final currentMonth =
        DateRange.month(currentTimestamp.year, currentTimestamp.month);
    final snapshot = SnapshotProjector.project(ledger);
    final monthlyFlow = PeriodFlowReportBuilder.build(ledger, currentMonth);
    final obligationsReport = OpenObligationsReportBuilder.build(ledger);

    final accountEntries = <({Asset asset, int balanceRp})>[];
    final investmentEntries = <({Asset asset, int balanceRp})>[];
    for (final asset in ledger.assets) {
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

    final sortedEvents = List<FinancialEvent>.of(ledger.events)
      ..sort((firstEvent, secondEvent) =>
          secondEvent.occurredAt.compareTo(firstEvent.occurredAt));

    isLoading = false;
    errorMessage = null;
    currentNetWorthRp = snapshot.currentNetWorthRp;
    projectedNetWorthRp = snapshot.projectedNetWorthRp;
    monthlyIncomeRp = monthlyFlow.totalInflowsRp;
    monthlySpendingRp = monthlyFlow.totalOutflowsRp;
    monthlySpendToIncomePercent = monthlyFlow.spendToIncomePercent;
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
