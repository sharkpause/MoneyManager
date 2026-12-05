import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/app.dart';
import 'package:money_manager/core/di/app_dependencies.dart';
import 'package:money_manager/core/formatters/rupiah_formatter.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/obligation.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('RupiahFormatter', () {
    test('formats zero, positive, and negative whole Rupiah values', () {
      expect(RupiahFormatter.format(0), 'Rp 0');
      expect(RupiahFormatter.format(150000), 'Rp 150.000');
      expect(RupiahFormatter.format(-50000), '-Rp 50.000');
      expect(RupiahFormatter.format(12500000), 'Rp 12.500.000');
    });
  });

  group('MoneyManagerApp adaptive shell & live Overview', () {
    Future<AppDependencies> seedDependencies() async {
      final dependencies = AppDependencies.inMemory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;

      await dependencies.ledgerRepository.saveCategory(
        Category(
          id: 'cat-sal',
          name: 'Salary',
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      await dependencies.ledgerRepository.saveCategory(
        Category(
          id: 'cat-food',
          name: 'Food',
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      await dependencies.ledgerRepository.saveAsset(
        Asset(
          id: 'acc-bca',
          name: 'BCA',
          type: AssetType.account,
          initialBalanceRp: 1000000,
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      await dependencies.ledgerRepository.saveObligation(
        Obligation(
          id: 'ob-cc',
          name: 'Credit Card',
          direction: ObligationDirection.owedByMe,
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      await dependencies.ledgerRepository.saveEvent(
        FinancialEvent(
          id: 'e-inc',
          type: EventType.income,
          amountRp: 2000000,
          occurredAt: timestamp,
          title: 'Payday',
          toAssetID: 'acc-bca',
          categoryID: 'cat-sal',
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      await dependencies.ledgerRepository.saveEvent(
        FinancialEvent(
          id: 'e-exp',
          type: EventType.expense,
          amountRp: 500000,
          occurredAt: timestamp,
          title: 'Groceries',
          fromAssetID: 'acc-bca',
          categoryID: 'cat-food',
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      await dependencies.ledgerRepository.saveEvent(
        FinancialEvent(
          id: 'e-debt',
          type: EventType.debtCreation,
          amountRp: 400000,
          occurredAt: timestamp,
          title: 'Phone Installment',
          obligationID: 'ob-cc',
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );

      return dependencies;
    }

    testWidgets('uses NavigationBar on compact width (< 600px) and shows live net worth',
        (tester) async {
      final dependencies = await seedDependencies();
      addTearDown(dependencies.dispose);

      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MoneyManagerApp(dependencies: dependencies));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Rp 2.500.000'), findsWidgets);
      expect(find.text('Rp 2.100.000'), findsOneWidget);
      expect(find.text('25.0%'), findsOneWidget);
    });

    testWidgets('uses NavigationRail on expanded width (>= 600px) and shows live net worth',
        (tester) async {
      final dependencies = await seedDependencies();
      addTearDown(dependencies.dispose);

      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MoneyManagerApp(dependencies: dependencies));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Rp 2.500.000'), findsWidgets);
      expect(find.text('Rp 2.100.000'), findsOneWidget);
      expect(find.text('25.0%'), findsOneWidget);
    });
  });
}
