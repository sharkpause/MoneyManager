enum RefundMode {
  netOffset,
  grossIgnoreRefunds,
}

enum DebtMode {
  paidInstallments,
  discretionaryOnly,
  committedDebtCreation,
}

class ReportLens {
  const ReportLens({
    this.refundMode = RefundMode.netOffset,
    this.includeTemporaryExpenses = false,
    this.debtMode = DebtMode.paidInstallments,
    this.includeInvestmentConversions = false,
    this.includeAssetValuationChanges = false,
  });

  final RefundMode refundMode;
  final bool includeTemporaryExpenses;
  final DebtMode debtMode;
  final bool includeInvestmentConversions;
  final bool includeAssetValuationChanges;

  ReportLens copyWith({
    RefundMode? refundMode,
    bool? includeTemporaryExpenses,
    DebtMode? debtMode,
    bool? includeInvestmentConversions,
    bool? includeAssetValuationChanges,
  }) {
    return ReportLens(
      refundMode: refundMode ?? this.refundMode,
      includeTemporaryExpenses:
          includeTemporaryExpenses ?? this.includeTemporaryExpenses,
      debtMode: debtMode ?? this.debtMode,
      includeInvestmentConversions:
          includeInvestmentConversions ?? this.includeInvestmentConversions,
      includeAssetValuationChanges:
          includeAssetValuationChanges ?? this.includeAssetValuationChanges,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ReportLens &&
            runtimeType == other.runtimeType &&
            refundMode == other.refundMode &&
            includeTemporaryExpenses == other.includeTemporaryExpenses &&
            debtMode == other.debtMode &&
            includeInvestmentConversions == other.includeInvestmentConversions &&
            includeAssetValuationChanges == other.includeAssetValuationChanges;
  }

  @override
  int get hashCode => Object.hash(
        refundMode,
        includeTemporaryExpenses,
        debtMode,
        includeInvestmentConversions,
        includeAssetValuationChanges,
      );
}
