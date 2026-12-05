import 'package:flutter/material.dart';

import '../../../domain/entities/financial_event.dart';

abstract final class EventPresentation {
  static String label(EventType type) {
    return switch (type) {
      EventType.income => 'Income',
      EventType.expense => 'Expense',
      EventType.transfer => 'Transfer',
      EventType.investmentPurchase => 'Investment Purchase',
      EventType.investmentSale => 'Investment Sale',
      EventType.temporaryExpense => 'Temporary Expense',
      EventType.reimbursement => 'Reimbursement',
      EventType.badDebt => 'Bad Debt',
      EventType.debtCreation => 'Debt Creation',
      EventType.debtPayment => 'Debt Payment',
      EventType.refund => 'Refund',
      EventType.assetAppreciation => 'Asset Appreciation',
      EventType.assetDepreciation => 'Asset Depreciation',
      EventType.adjustment => 'Adjustment',
    };
  }

  static IconData icon(EventType type) {
    return switch (type) {
      EventType.income => Icons.south_west_outlined,
      EventType.expense => Icons.north_east_outlined,
      EventType.transfer => Icons.swap_horiz_outlined,
      EventType.investmentPurchase => Icons.trending_up_outlined,
      EventType.investmentSale => Icons.trending_down_outlined,
      EventType.temporaryExpense => Icons.person_add_alt_outlined,
      EventType.reimbursement => Icons.handshake_outlined,
      EventType.badDebt => Icons.money_off_outlined,
      EventType.debtCreation => Icons.credit_card_outlined,
      EventType.debtPayment => Icons.payments_outlined,
      EventType.refund => Icons.undo_outlined,
      EventType.assetAppreciation => Icons.show_chart_outlined,
      EventType.assetDepreciation => Icons.multiline_chart_outlined,
      EventType.adjustment => Icons.tune_outlined,
    };
  }

  static String formatShortDate(int epochMilliseconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(epochMilliseconds);
    final year = date.year.toString();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
