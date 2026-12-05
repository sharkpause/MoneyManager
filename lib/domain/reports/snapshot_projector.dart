import '../entities/asset.dart';
import '../entities/financial_event.dart';
import '../entities/ledger_data.dart';
import '../entities/obligation.dart';

class PointInTimeSnapshot {
  const PointInTimeSnapshot({
    required this.asOfMilliseconds,
    required this.assetBalancesRp,
    required this.obligationBalancesRp,
    required this.totalAccountsRp,
    required this.totalInvestmentsRp,
    required this.totalAssetsRp,
    required this.totalOwedToMeRp,
    required this.totalOwedByMeRp,
    required this.currentNetWorthRp,
    required this.projectedNetWorthRp,
  });

  final int? asOfMilliseconds;
  final Map<String, int> assetBalancesRp;
  final Map<String, int> obligationBalancesRp;
  final int totalAccountsRp;
  final int totalInvestmentsRp;
  final int totalAssetsRp;
  final int totalOwedToMeRp;
  final int totalOwedByMeRp;
  final int currentNetWorthRp;
  final int projectedNetWorthRp;
}

abstract final class SnapshotProjector {
  static PointInTimeSnapshot project(
    LedgerData ledger, {
    int? atMilliseconds,
  }) {
    final assetBalances = <String, int>{
      for (final asset in ledger.assets) asset.id: asset.initialBalanceRp,
    };
    final obligationBalances = <String, int>{
      for (final obligation in ledger.obligations)
        obligation.id: obligation.initialAmountRp,
    };

    for (final event in ledger.events) {
      if (atMilliseconds != null && event.occurredAt > atMilliseconds) {
        continue;
      }

      if (event.fromAssetID != null &&
          assetBalances.containsKey(event.fromAssetID)) {
        assetBalances[event.fromAssetID!] =
            assetBalances[event.fromAssetID!]! - event.amountRp;
      }
      if (event.toAssetID != null &&
          assetBalances.containsKey(event.toAssetID)) {
        assetBalances[event.toAssetID!] =
            assetBalances[event.toAssetID!]! + event.amountRp;
      }

      final obligationID = event.obligationID;
      if (obligationID != null &&
          obligationBalances.containsKey(obligationID)) {
        final obligation = ledger.obligationsByID[obligationID]!;
        switch (obligation.direction) {
          case ObligationDirection.owedByMe:
            if (event.type == EventType.debtCreation) {
              obligationBalances[obligationID] =
                  obligationBalances[obligationID]! + event.amountRp;
            } else if (event.type == EventType.debtPayment) {
              obligationBalances[obligationID] =
                  obligationBalances[obligationID]! - event.amountRp;
            }
          case ObligationDirection.owedToMe:
            if (event.type == EventType.temporaryExpense) {
              obligationBalances[obligationID] =
                  obligationBalances[obligationID]! + event.amountRp;
            } else if (event.type == EventType.reimbursement ||
                event.type == EventType.badDebt) {
              obligationBalances[obligationID] =
                  obligationBalances[obligationID]! - event.amountRp;
            }
        }
      }
    }

    var totalAccountsRp = 0;
    var totalInvestmentsRp = 0;
    for (final asset in ledger.assets) {
      final balanceRp = assetBalances[asset.id] ?? 0;
      switch (asset.type) {
        case AssetType.account:
          totalAccountsRp += balanceRp;
        case AssetType.investment:
          totalInvestmentsRp += balanceRp;
      }
    }

    var totalOwedToMeRp = 0;
    var totalOwedByMeRp = 0;
    for (final obligation in ledger.obligations) {
      final remainingRp = obligationBalances[obligation.id] ?? 0;
      switch (obligation.direction) {
        case ObligationDirection.owedToMe:
          totalOwedToMeRp += remainingRp;
        case ObligationDirection.owedByMe:
          totalOwedByMeRp += remainingRp;
      }
    }

    final totalAssetsRp = totalAccountsRp + totalInvestmentsRp;
    final currentNetWorthRp = totalAssetsRp + totalOwedToMeRp;
    final projectedNetWorthRp = currentNetWorthRp - totalOwedByMeRp;

    return PointInTimeSnapshot(
      asOfMilliseconds: atMilliseconds,
      assetBalancesRp: Map.unmodifiable(assetBalances),
      obligationBalancesRp: Map.unmodifiable(obligationBalances),
      totalAccountsRp: totalAccountsRp,
      totalInvestmentsRp: totalInvestmentsRp,
      totalAssetsRp: totalAssetsRp,
      totalOwedToMeRp: totalOwedToMeRp,
      totalOwedByMeRp: totalOwedByMeRp,
      currentNetWorthRp: currentNetWorthRp,
      projectedNetWorthRp: projectedNetWorthRp,
    );
  }
}
