import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/result/result.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/ledger_data.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/validators/category_validator.dart';
import 'package:money_manager/domain/validators/event_validator.dart';

void main() {
  const defaultTimestamp = 1;
  const foodCategory = Category(
    id: 'cat-a',
    name: 'Food',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const coffeeCategory = Category(
    id: 'cat-b',
    name: 'Coffee',
    parentID: 'cat-a',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const beansCategory = Category(
    id: 'cat-c',
    name: 'Beans',
    parentID: 'cat-b',
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );

  const bcaAccount = Asset(
    id: 'acc-1',
    name: 'BCA',
    type: AssetType.account,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const jagoAccount = Asset(
    id: 'acc-2',
    name: 'Jago',
    type: AssetType.account,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const bbcaInvestment = Asset(
    id: 'inv-1',
    name: 'BBCA',
    type: AssetType.investment,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const creditCardObligation = Obligation(
    id: 'ob-by',
    name: 'CC',
    direction: ObligationDirection.owedByMe,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  const friendObligation = Obligation(
    id: 'ob-to',
    name: 'Friend',
    direction: ObligationDirection.owedToMe,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  final baseExpense = FinancialEvent(
    id: 'exp-base',
    type: EventType.expense,
    amountRp: 100000,
    occurredAt: defaultTimestamp,
    fromAssetID: bcaAccount.id,
    categoryID: foodCategory.id,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );
  final baseIncome = FinancialEvent(
    id: 'inc-base',
    type: EventType.income,
    amountRp: 500000,
    occurredAt: defaultTimestamp,
    toAssetID: bcaAccount.id,
    categoryID: foodCategory.id,
    createdAt: defaultTimestamp,
    updatedAt: defaultTimestamp,
  );

  final ledger = LedgerData(
    categories: const [foodCategory, coffeeCategory, beansCategory],
    assets: const [bcaAccount, jagoAccount, bbcaInvestment],
    obligations: const [creditCardObligation, friendObligation],
    events: [baseExpense, baseIncome],
    journalEntries: const [],
  );

  group('CategoryValidator', () {
    test('rejects empty name, self parent, missing parent, and cycles', () {
      expect(
        CategoryValidator.validate(foodCategory.copyWith(name: '   '), ledger),
        isA<Err<void>>(),
      );
      expect(
        CategoryValidator.validate(
          foodCategory.copyWith(parentID: () => foodCategory.id),
          ledger,
        ),
        isA<Err<void>>(),
      );
      expect(
        CategoryValidator.validate(
          foodCategory.copyWith(parentID: () => 'missing'),
          ledger,
        ),
        isA<Err<void>>(),
      );
      expect(
        CategoryValidator.validate(
          foodCategory.copyWith(parentID: () => beansCategory.id),
          ledger,
        ),
        isA<Err<void>>(),
      );
      expect(
        CategoryValidator.validate(
          const Category(
            id: 'cat-d',
            name: 'Tea',
            parentID: 'cat-a',
            createdAt: defaultTimestamp,
            updatedAt: defaultTimestamp,
          ),
          ledger,
        ),
        isA<Ok<void>>(),
      );
    });
  });

  group('EventValidator', () {
    FinancialEvent buildEvent({
      String id = 'e-test',
      required EventType type,
      int amountRp = 10000,
      String? fromAssetID,
      String? toAssetID,
      String? obligationID,
      String? categoryID,
      String? relatedEventID,
    }) {
      return FinancialEvent(
        id: id,
        type: type,
        amountRp: amountRp,
        occurredAt: defaultTimestamp,
        fromAssetID: fromAssetID,
        toAssetID: toAssetID,
        obligationID: obligationID,
        categoryID: categoryID,
        relatedEventID: relatedEventID,
        createdAt: defaultTimestamp,
        updatedAt: defaultTimestamp,
      );
    }

    test('accepts valid configurations for all 14 event types', () {
      final validEvents = [
        buildEvent(
          type: EventType.income,
          toAssetID: bcaAccount.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(
          type: EventType.expense,
          fromAssetID: bcaAccount.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(
          type: EventType.transfer,
          fromAssetID: bcaAccount.id,
          toAssetID: jagoAccount.id,
        ),
        buildEvent(
          type: EventType.investmentPurchase,
          fromAssetID: bcaAccount.id,
          toAssetID: bbcaInvestment.id,
        ),
        buildEvent(
          type: EventType.investmentSale,
          fromAssetID: bbcaInvestment.id,
          toAssetID: bcaAccount.id,
        ),
        buildEvent(
          type: EventType.temporaryExpense,
          fromAssetID: bcaAccount.id,
          obligationID: friendObligation.id,
        ),
        buildEvent(
          type: EventType.reimbursement,
          toAssetID: bcaAccount.id,
          obligationID: friendObligation.id,
        ),
        buildEvent(
          type: EventType.badDebt,
          obligationID: friendObligation.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(
          type: EventType.debtCreation,
          obligationID: creditCardObligation.id,
        ),
        buildEvent(
          type: EventType.debtPayment,
          fromAssetID: bcaAccount.id,
          obligationID: creditCardObligation.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(
          type: EventType.refund,
          toAssetID: bcaAccount.id,
          relatedEventID: baseExpense.id,
        ),
        buildEvent(
          type: EventType.assetAppreciation,
          toAssetID: bbcaInvestment.id,
        ),
        buildEvent(
          type: EventType.assetDepreciation,
          fromAssetID: bbcaInvestment.id,
        ),
        buildEvent(type: EventType.adjustment, toAssetID: bcaAccount.id),
        buildEvent(type: EventType.adjustment, fromAssetID: bbcaInvestment.id),
      ];

      for (final event in validEvents) {
        expect(
          EventValidator.validate(event, ledger),
          isA<Ok<void>>(),
          reason: '${event.type.databaseValue} should be valid',
        );
      }
    });

    test('rejects invalid amounts, asset types, obligation directions, and refund overflows',
        () {
      final invalidEvents = [
        buildEvent(
          type: EventType.expense,
          amountRp: 0,
          fromAssetID: bcaAccount.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(type: EventType.income, toAssetID: bcaAccount.id),
        buildEvent(
          type: EventType.expense,
          fromAssetID: bbcaInvestment.id,
          categoryID: foodCategory.id,
        ),
        buildEvent(
          type: EventType.transfer,
          fromAssetID: bcaAccount.id,
          toAssetID: bcaAccount.id,
        ),
        buildEvent(
          type: EventType.investmentPurchase,
          fromAssetID: bcaAccount.id,
          toAssetID: jagoAccount.id,
        ),
        buildEvent(
          type: EventType.temporaryExpense,
          fromAssetID: bcaAccount.id,
          obligationID: creditCardObligation.id,
        ),
        buildEvent(
          type: EventType.debtPayment,
          fromAssetID: bcaAccount.id,
          obligationID: creditCardObligation.id,
        ),
        buildEvent(
          type: EventType.refund,
          toAssetID: bcaAccount.id,
          relatedEventID: baseIncome.id,
        ),
        buildEvent(
          type: EventType.refund,
          amountRp: 150000,
          toAssetID: bcaAccount.id,
          relatedEventID: baseExpense.id,
        ),
        buildEvent(
          type: EventType.adjustment,
          fromAssetID: bcaAccount.id,
          toAssetID: jagoAccount.id,
        ),
        buildEvent(type: EventType.adjustment),
      ];

      for (final event in invalidEvents) {
        expect(
          EventValidator.validate(event, ledger),
          isA<Err<void>>(),
          reason: '${event.type.databaseValue} invalid case should fail',
        );
      }
    });
  });
}
