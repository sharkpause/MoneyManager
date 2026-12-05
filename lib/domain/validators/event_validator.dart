import '../../core/result/result.dart';
import '../entities/asset.dart';
import '../entities/financial_event.dart';
import '../entities/ledger_data.dart';
import '../entities/obligation.dart';

abstract final class EventValidator {
  static Result<void> validate(FinancialEvent event, LedgerData ledger) {
    if (event.amountRp <= 0) {
      return const Err('Event amount must be strictly greater than zero.');
    }

    if (event.categoryID != null &&
        !ledger.categoriesByID.containsKey(event.categoryID)) {
      return Err('Category "${event.categoryID}" does not exist.');
    }

    final Result<void>? validationError;
    switch (event.type) {
      case EventType.income:
        validationError = checkNullConstraints(
              fromMustBeNull: true,
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              categoryRequired: true,
              event: event,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.account,
              'toAssetID',
              ledger,
            );

      case EventType.expense:
        validationError = checkNullConstraints(
              toMustBeNull: true,
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              categoryRequired: true,
              event: event,
            ) ??
            requireAsset(
              event.fromAssetID,
              AssetType.account,
              'fromAssetID',
              ledger,
            );

      case EventType.transfer:
        validationError = checkNullConstraints(
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            (event.fromAssetID != null && event.fromAssetID == event.toAssetID
                ? const Err(
                    'Transfer source and destination accounts must differ.',
                  )
                : null) ??
            requireAsset(
              event.fromAssetID,
              AssetType.account,
              'fromAssetID',
              ledger,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.account,
              'toAssetID',
              ledger,
            );

      case EventType.investmentPurchase:
        validationError = checkNullConstraints(
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.fromAssetID,
              AssetType.account,
              'fromAssetID',
              ledger,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.investment,
              'toAssetID',
              ledger,
            );

      case EventType.investmentSale:
        validationError = checkNullConstraints(
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.fromAssetID,
              AssetType.investment,
              'fromAssetID',
              ledger,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.account,
              'toAssetID',
              ledger,
            );

      case EventType.temporaryExpense:
        validationError = checkNullConstraints(
              toMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.fromAssetID,
              AssetType.account,
              'fromAssetID',
              ledger,
            ) ??
            requireObligation(
              event.obligationID,
              ObligationDirection.owedToMe,
              ledger,
            );

      case EventType.reimbursement:
        validationError = checkNullConstraints(
              fromMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.account,
              'toAssetID',
              ledger,
            ) ??
            requireObligation(
              event.obligationID,
              ObligationDirection.owedToMe,
              ledger,
            );

      case EventType.badDebt:
        validationError = checkNullConstraints(
              fromMustBeNull: true,
              toMustBeNull: true,
              relatedMustBeNull: true,
              categoryRequired: true,
              event: event,
            ) ??
            requireObligation(
              event.obligationID,
              ObligationDirection.owedToMe,
              ledger,
            );

      case EventType.debtCreation:
        validationError = checkNullConstraints(
              fromMustBeNull: true,
              toMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireObligation(
              event.obligationID,
              ObligationDirection.owedByMe,
              ledger,
            );

      case EventType.debtPayment:
        validationError = checkNullConstraints(
              toMustBeNull: true,
              relatedMustBeNull: true,
              categoryRequired: true,
              event: event,
            ) ??
            requireAsset(
              event.fromAssetID,
              AssetType.account,
              'fromAssetID',
              ledger,
            ) ??
            requireObligation(
              event.obligationID,
              ObligationDirection.owedByMe,
              ledger,
            );

      case EventType.refund:
        validationError = checkNullConstraints(
              fromMustBeNull: true,
              obligationMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.account,
              'toAssetID',
              ledger,
            ) ??
            validateRefundTarget(event, ledger);

      case EventType.assetAppreciation:
        validationError = checkNullConstraints(
              fromMustBeNull: true,
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.toAssetID,
              AssetType.investment,
              'toAssetID',
              ledger,
            );

      case EventType.assetDepreciation:
        validationError = checkNullConstraints(
              toMustBeNull: true,
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            requireAsset(
              event.fromAssetID,
              AssetType.investment,
              'fromAssetID',
              ledger,
            );

      case EventType.adjustment:
        final hasFromAsset = event.fromAssetID != null;
        final hasToAsset = event.toAssetID != null;
        validationError = checkNullConstraints(
              obligationMustBeNull: true,
              relatedMustBeNull: true,
              event: event,
            ) ??
            (hasFromAsset == hasToAsset
                ? const Err(
                    'Adjustment must specify exactly one of fromAssetID or toAssetID.',
                  )
                : null) ??
            requireAsset(
              event.fromAssetID ?? event.toAssetID,
              null,
              'asset',
              ledger,
            );
    }

    return validationError ?? const Ok(null);
  }

  static Result<void>? checkNullConstraints({
    required FinancialEvent event,
    bool fromMustBeNull = false,
    bool toMustBeNull = false,
    bool obligationMustBeNull = false,
    bool relatedMustBeNull = false,
    bool categoryRequired = false,
  }) {
    if (fromMustBeNull && event.fromAssetID != null) {
      return Err('${event.type.databaseValue} cannot set fromAssetID.');
    }
    if (toMustBeNull && event.toAssetID != null) {
      return Err('${event.type.databaseValue} cannot set toAssetID.');
    }
    if (obligationMustBeNull && event.obligationID != null) {
      return Err('${event.type.databaseValue} cannot set obligationID.');
    }
    if (relatedMustBeNull && event.relatedEventID != null) {
      return Err('${event.type.databaseValue} cannot set relatedEventID.');
    }
    if (categoryRequired && event.categoryID == null) {
      return Err('${event.type.databaseValue} requires a categoryID.');
    }
    return null;
  }

  static Result<void>? requireAsset(
    String? assetID,
    AssetType? expectedType,
    String fieldName,
    LedgerData ledger,
  ) {
    if (assetID == null) {
      return Err('$fieldName is required.');
    }
    final asset = ledger.assetsByID[assetID];
    if (asset == null) {
      return Err('Asset "$assetID" does not exist.');
    }
    if (expectedType != null && asset.type != expectedType) {
      return Err(
        'Asset "${asset.name}" must be of type ${expectedType.databaseValue}.',
      );
    }
    return null;
  }

  static Result<void>? requireObligation(
    String? obligationID,
    ObligationDirection expectedDirection,
    LedgerData ledger,
  ) {
    if (obligationID == null) {
      return const Err('obligationID is required.');
    }
    final obligation = ledger.obligationsByID[obligationID];
    if (obligation == null) {
      return Err('Obligation "$obligationID" does not exist.');
    }
    if (obligation.direction != expectedDirection) {
      return Err(
        'Obligation "${obligation.name}" must have direction ${expectedDirection.databaseValue}.',
      );
    }
    return null;
  }

  static Result<void>? validateRefundTarget(
    FinancialEvent event,
    LedgerData ledger,
  ) {
    final targetEventID = event.relatedEventID;
    if (targetEventID == null) {
      return const Err('Refund requires relatedEventID.');
    }
    if (targetEventID == event.id) {
      return const Err('Refund cannot reference itself.');
    }

    final originalEvent = ledger.eventsByID[targetEventID];
    if (originalEvent == null) {
      return Err('Original event "$targetEventID" does not exist.');
    }
    if (originalEvent.type != EventType.expense &&
        originalEvent.type != EventType.badDebt) {
      return const Err('Refund must reference an expense or bad_debt event.');
    }

    var otherRefundsTotalRp = 0;
    for (final existingEvent in ledger.events) {
      if (existingEvent.type == EventType.refund &&
          existingEvent.relatedEventID == targetEventID &&
          existingEvent.id != event.id) {
        otherRefundsTotalRp += existingEvent.amountRp;
      }
    }

    if (otherRefundsTotalRp + event.amountRp > originalEvent.amountRp) {
      return Err(
        'Total refunds (${otherRefundsTotalRp + event.amountRp}) exceed original amount (${originalEvent.amountRp}).',
      );
    }

    return null;
  }
}
