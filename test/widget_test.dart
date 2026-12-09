import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/app.dart';
import 'package:money_manager/core/di/app_dependencies.dart';
import 'package:money_manager/core/formatters/rupiah_formatter.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/ui/core/widgets/motion_widgets.dart';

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

  group('MoneyManagerApp adaptive shell & all 4 branches', () {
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

    testWidgets('navigates all 4 branches cleanly on compact width (< 600px)',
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

      await tester.tap(find.text('Ledger'));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byType(AnimatedBranchContainer), findsOneWidget);
      expect(find.text('Rp 2.100.000'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('Rp 2.100.000'), findsNothing);
      expect(find.text('Groceries'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('BCA'), findsWidgets);

      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Groceries'), findsOneWidget);

      final indicatorFinder = find.byKey(
        const ValueKey('draggable-tab-indicator'),
      );
      final initialIndicatorLeft = tester.getTopLeft(indicatorFinder).dx;
      final eventsTabCenter = tester.getCenter(find.text('Events'));
      final assetsTabCenter = tester.getCenter(find.text('Assets'));
      final dragDistance = assetsTabCenter - eventsTabCenter;

      final dragGesture = await tester.startGesture(eventsTabCenter);
      await tester.pump();
      await dragGesture.moveBy(dragDistance * 0.5);
      await tester.pump();

      final midDragIndicatorLeft = tester.getTopLeft(indicatorFinder).dx;
      expect(midDragIndicatorLeft, greaterThan(initialIndicatorLeft));
      expect(
        midDragIndicatorLeft,
        lessThan(initialIndicatorLeft + dragDistance.dx),
      );

      await dragGesture.moveBy(dragDistance * 0.5);
      await tester.pump();
      await dragGesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('BCA'), findsWidgets);

      await tester.tap(find.text('Events'));
      await tester.pumpAndSettle();

      final searchFieldFinder = find.widgetWithText(
        TextField,
        'Search events, categories, accounts...',
      );
      final typeDropdownFinder =
          find.byType(DropdownButtonFormField<EventType?>);
      expect(
        tester.getTopLeft(typeDropdownFinder).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(searchFieldFinder).dy),
      );

      await tester.tap(searchFieldFinder);
      await tester.pump();
      final searchEditable = tester.widget<EditableText>(
        find.descendant(
          of: searchFieldFinder,
          matching: find.byType(EditableText),
        ),
      );
      expect(searchEditable.focusNode.hasFocus, isTrue);

      await tester.tap(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Ledger'),
        ),
      );
      await tester.pump();
      expect(searchEditable.focusNode.hasFocus, isFalse);

      await tester.tap(find.text('Event'));
      await tester.pumpAndSettle();
      expect(find.text('Record Event'), findsOneWidget);

      final amountFieldFinder = find.widgetWithText(TextField, 'Amount (Rp)');
      await tester.tap(amountFieldFinder);
      await tester.pump();
      final amountEditable = tester.widget<EditableText>(
        find.descendant(
          of: amountFieldFinder,
          matching: find.byType(EditableText),
        ),
      );
      expect(amountEditable.focusNode.hasFocus, isTrue);

      await tester.tap(find.text('Record Event'));
      await tester.pump();
      expect(amountEditable.focusNode.hasFocus, isFalse);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.byType(PieChart), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Asset Allocation'), findsOneWidget);

      await tester.tap(find.text('Sync'));
      await tester.pumpAndSettle();
      expect(find.text('Export .db Snapshot'), findsOneWidget);
      expect(find.text('Google Drive Sync'), findsOneWidget);
    });

    testWidgets('navigates all 4 branches cleanly on expanded width (>= 600px)',
        (tester) async {
      final dependencies = await seedDependencies();
      addTearDown(dependencies.dispose);

      tester.view.physicalSize = const Size(1000, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MoneyManagerApp(dependencies: dependencies));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Rp 2.500.000'), findsWidgets);
      expect(find.text('Rp 2.100.000'), findsOneWidget);

      await tester.tap(find.text('Ledger'));
      await tester.pumpAndSettle();
      expect(find.text('Payday'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('BCA'), findsWidgets);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.byType(PieChart), findsOneWidget);

      final monthlyTabCenter = tester.getCenter(find.text('Monthly'));
      final trendsTabCenter = tester.getCenter(find.text('Trends'));
      await tester.dragFrom(
        monthlyTabCenter,
        trendsTabCenter - monthlyTabCenter,
      );
      await tester.pumpAndSettle();
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);

      await tester.tap(find.text('Sync'));
      await tester.pumpAndSettle();
      expect(find.text('Local SQLite Snapshot (.db)'), findsOneWidget);
    });
  });
}
