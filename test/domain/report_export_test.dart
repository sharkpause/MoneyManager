import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/data/export/report_export_service.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/journal_entry.dart';
import 'package:money_manager/domain/entities/ledger_data.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/reports/report_export_data.dart';
import 'package:money_manager/domain/reports/report_lens.dart';

void main() {
  LedgerData buildSampleLedger() {
    final janIncomeAt = DateTime(2026, 1, 5, 9).millisecondsSinceEpoch;
    final janCoffeeAt = DateTime(2026, 1, 10, 14).millisecondsSinceEpoch;
    final janLunchAt = DateTime(2026, 1, 12, 12).millisecondsSinceEpoch;
    final decExpenseAt = DateTime(2025, 12, 20, 18).millisecondsSinceEpoch;

    return LedgerData(
      categories: const [
        Category(id: 'cat-sal', name: 'Salary', createdAt: 1, updatedAt: 1),
        Category(id: 'cat-food', name: 'Food', createdAt: 1, updatedAt: 1),
        Category(
          id: 'cat-coffee',
          name: 'Coffee',
          parentID: 'cat-food',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      assets: const [
        Asset(
          id: 'acc-bca',
          name: 'BCA',
          type: AssetType.account,
          initialBalanceRp: 1000000,
          createdAt: 1,
          updatedAt: 1,
        ),
        Asset(
          id: 'inv-stock',
          name: 'IDX ETF',
          type: AssetType.investment,
          initialBalanceRp: 500000,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      obligations: const [
        Obligation(
          id: 'ob-split',
          name: 'Dinner Split',
          direction: ObligationDirection.owedToMe,
          counterparty: 'Budi',
          initialAmountRp: 150000,
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      events: [
        FinancialEvent(
          id: 'evt-dec-trip',
          type: EventType.expense,
          amountRp: 300000,
          occurredAt: decExpenseAt,
          title: 'Train Ticket',
          fromAssetID: 'acc-bca',
          categoryID: 'cat-food',
          createdAt: 1,
          updatedAt: 1,
        ),
        FinancialEvent(
          id: 'evt-jan-sal',
          type: EventType.income,
          amountRp: 5000000,
          occurredAt: janIncomeAt,
          title: 'Monthly Salary',
          toAssetID: 'acc-bca',
          categoryID: 'cat-sal',
          createdAt: 1,
          updatedAt: 1,
        ),
        FinancialEvent(
          id: 'evt-jan-coffee',
          type: EventType.expense,
          amountRp: 45000,
          occurredAt: janCoffeeAt,
          title: 'Iced Latte',
          fromAssetID: 'acc-bca',
          categoryID: 'cat-coffee',
          createdAt: 1,
          updatedAt: 1,
        ),
        FinancialEvent(
          id: 'evt-jan-lunch',
          type: EventType.expense,
          amountRp: 55000,
          occurredAt: janLunchAt,
          title: 'Warteg | Special',
          fromAssetID: 'acc-bca',
          categoryID: 'cat-food',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
      journalEntries: [
        JournalEntry(
          id: 'note-1',
          content: 'Includes extra espresso shot',
          occurredAt: janCoffeeAt,
          eventID: 'evt-jan-coffee',
          createdAt: 1,
          updatedAt: 1,
        ),
      ],
    );
  }

  test('ReportExportBuilder and MarkdownFormatter support selectedMonth, trendWindow, and allTime scopes', () {
    final ledger = buildSampleLedger();

    final monthBundle = ReportExportBuilder.build(
      ledger: ledger,
      scope: ReportExportScope.selectedMonth,
      selectedYear: 2026,
      selectedMonth: 1,
      trendMonthCount: 6,
      lens: const ReportLens(),
    );

    expect(monthBundle.scopeLabel, 'January 2026');
    expect(monthBundle.suggestedBaseFileName, 'money_manager_2026-01');
    expect(monthBundle.periodReport.totalInflowsRp, 5000000);
    expect(monthBundle.periodReport.totalOutflowsRp, 100000);
    expect(monthBundle.trendPoints, isEmpty);
    expect(monthBundle.events.length, 3);
    expect(
      monthBundle.outflowCategories.map((row) => row.categoryPath),
      ['Food', 'Food → Generic', 'Food → Coffee'],
    );
    expect(monthBundle.assets.length, 2);
    expect(monthBundle.openObligations.single.remainingRp, 150000);

    final monthMarkdown = ReportMarkdownFormatter.format(monthBundle);
    expect(monthMarkdown, contains('# Financial Report — January 2026'));
    expect(monthMarkdown, contains('| Total Inflows | Rp 5.000.000 |'));
    expect(monthMarkdown, contains('| Total Outflows | Rp 100.000 |'));
    expect(monthMarkdown, contains('Food → Coffee'));
    expect(monthMarkdown, contains('Warteg \\| Special'));
    expect(monthMarkdown, contains('Includes extra espresso shot'));
    expect(monthMarkdown, isNot(contains('## Monthly Trend')));

    final trendBundle = ReportExportBuilder.build(
      ledger: ledger,
      scope: ReportExportScope.trendWindow,
      selectedYear: 2026,
      selectedMonth: 1,
      trendMonthCount: 2,
      lens: const ReportLens(),
    );
    expect(trendBundle.trendPoints.length, 2);
    expect(trendBundle.periodReport.totalOutflowsRp, 400000);
    expect(trendBundle.events.length, 4);

    final trendMarkdown = ReportMarkdownFormatter.format(trendBundle);
    expect(trendMarkdown, contains('## Monthly Trend'));
    expect(trendMarkdown, contains('2025-12'));
    expect(trendMarkdown, contains('2026-01'));

    final allTimeBundle = ReportExportBuilder.build(
      ledger: ledger,
      scope: ReportExportScope.allTime,
      selectedYear: 2026,
      selectedMonth: 1,
      trendMonthCount: 6,
      lens: const ReportLens(),
    );
    expect(allTimeBundle.scopeLabel, 'All Time');
    expect(allTimeBundle.suggestedBaseFileName, 'money_manager_all_time');
    expect(allTimeBundle.trendPoints.length, 2);
    expect(allTimeBundle.events.length, 4);
  });

  test('ReportExportService.buildXlsxBytes generates multi-sheet Excel workbook with integer Rp values', () {
    final ledger = buildSampleLedger();
    final bundle = ReportExportBuilder.build(
      ledger: ledger,
      scope: ReportExportScope.trendWindow,
      selectedYear: 2026,
      selectedMonth: 1,
      trendMonthCount: 2,
      lens: const ReportLens(),
    );

    const service = ReportExportService();
    final bytes = service.buildXlsxBytes(bundle);
    expect(bytes, isNotEmpty);

    final decodedWorkbook = Excel.decodeBytes(bytes);
    expect(
      decodedWorkbook.sheets.keys,
      containsAll([
        'Summary',
        'Categories',
        'Monthly Trend',
        'Events',
        'Net Worth & Obligations',
      ]),
    );

    final summaryRows = decodedWorkbook.sheets['Summary']!.rows;
    final inflowsCell = summaryRows
        .firstWhere((row) => (row[0]?.value as TextCellValue?)?.value.text == 'Total Inflows (Rp)')[1]
        ?.value;
    expect(inflowsCell, isA<IntCellValue>());
    expect((inflowsCell! as IntCellValue).value, 5000000);

    final eventsRows = decodedWorkbook.sheets['Events']!.rows;
    // Header + 4 events across Dec 2025 & Jan 2026
    expect(eventsRows.length, 5);
  });
}
