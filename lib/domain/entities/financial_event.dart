enum EventType {
  income('income'),
  expense('expense'),
  transfer('transfer'),
  investmentPurchase('investment_purchase'),
  investmentSale('investment_sale'),
  temporaryExpense('temporary_expense'),
  reimbursement('reimbursement'),
  badDebt('bad_debt'),
  debtCreation('debt_creation'),
  debtPayment('debt_payment'),
  refund('refund'),
  assetAppreciation('asset_appreciation'),
  assetDepreciation('asset_depreciation'),
  adjustment('adjustment');

  const EventType(this.databaseValue);

  final String databaseValue;

  static EventType fromDatabaseValue(String value) {
    for (final item in values) {
      if (item.databaseValue == value) return item;
    }
    throw ArgumentError.value(value, 'value', 'Unknown EventType');
  }
}

class FinancialEvent {
  const FinancialEvent({
    required this.id,
    required this.type,
    required this.amountRp,
    required this.occurredAt,
    this.title,
    this.fromAssetID,
    this.toAssetID,
    this.obligationID,
    this.categoryID,
    this.relatedEventID,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final EventType type;
  final int amountRp;
  final int occurredAt;
  final String? title;
  final String? fromAssetID;
  final String? toAssetID;
  final String? obligationID;
  final String? categoryID;
  final String? relatedEventID;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  FinancialEvent copyWith({
    String? id,
    EventType? type,
    int? amountRp,
    int? occurredAt,
    String? Function()? title,
    String? Function()? fromAssetID,
    String? Function()? toAssetID,
    String? Function()? obligationID,
    String? Function()? categoryID,
    String? Function()? relatedEventID,
    int? createdAt,
    int? updatedAt,
    int? Function()? deletedAt,
  }) {
    return FinancialEvent(
      id: id ?? this.id,
      type: type ?? this.type,
      amountRp: amountRp ?? this.amountRp,
      occurredAt: occurredAt ?? this.occurredAt,
      title: title != null ? title() : this.title,
      fromAssetID: fromAssetID != null ? fromAssetID() : this.fromAssetID,
      toAssetID: toAssetID != null ? toAssetID() : this.toAssetID,
      obligationID: obligationID != null ? obligationID() : this.obligationID,
      categoryID: categoryID != null ? categoryID() : this.categoryID,
      relatedEventID:
          relatedEventID != null ? relatedEventID() : this.relatedEventID,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FinancialEvent &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            type == other.type &&
            amountRp == other.amountRp &&
            occurredAt == other.occurredAt &&
            title == other.title &&
            fromAssetID == other.fromAssetID &&
            toAssetID == other.toAssetID &&
            obligationID == other.obligationID &&
            categoryID == other.categoryID &&
            relatedEventID == other.relatedEventID &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt &&
            deletedAt == other.deletedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        type,
        amountRp,
        occurredAt,
        title,
        fromAssetID,
        toAssetID,
        obligationID,
        categoryID,
        relatedEventID,
        createdAt,
        updatedAt,
        deletedAt,
      );
}
