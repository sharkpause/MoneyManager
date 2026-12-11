import '../../core/formatters/rupiah_formatter.dart';
import '../entities/asset.dart';
import '../entities/category.dart';
import '../entities/financial_event.dart';
import '../entities/journal_entry.dart';
import '../entities/ledger_data.dart';
import 'category_rollup.dart';
import 'open_obligations_report.dart';
import 'period_flow_report.dart';
import 'period_resolver.dart';
import 'report_lens.dart';
import 'snapshot_projector.dart';
import 'trend_report.dart';

enum ReportExportScope {
  selectedMonth,
  trendWindow,
  allTime,
}

enum ReportExportFormat {
  markdown,
  xlsx,
}

class ExportCategoryRow {
  const ExportCategoryRow({
    required this.categoryPath,
    required this.amountRp,
    required this.sharePercent,
    required this.eventCount,
  });

  final String categoryPath;
  final int amountRp;
  final double sharePercent;
  final int eventCount;
}

class ExportEventRow {
  const ExportEventRow({
    required this.dateLabel,
    required this.typeLabel,
    required this.title,
    required this.amountRp,
    required this.categoryPath,
    required this.fromAssetName,
    required this.toAssetName,
    required this.obligationName,
    required this.notes,
  });

  final String dateLabel;
  final String typeLabel;
  final String title;
  final int amountRp;
  final String categoryPath;
  final String fromAssetName;
  final String toAssetName;
  final String obligationName;
  final String notes;
}

class ExportAssetRow {
  const ExportAssetRow({
    required this.name,
    required this.typeLabel,
    required this.categoryPath,
    required this.balanceRp,
    required this.isArchived,
  });

  final String name;
  final String typeLabel;
  final String categoryPath;
  final int balanceRp;
  final bool isArchived;
}

class ExportObligationRow {
  const ExportObligationRow({
    required this.name,
    required this.directionLabel,
    required this.counterparty,
    required this.remainingRp,
    required this.totalCreatedRp,
  });

  final String name;
  final String directionLabel;
  final String counterparty;
  final int remainingRp;
  final int totalCreatedRp;
}

class ReportExportBundle {
  const ReportExportBundle({
    required this.scope,
    required this.scopeLabel,
    required this.suggestedBaseFileName,
    required this.lens,
    required this.periodReport,
    required this.trendPoints,
    required this.snapshot,
    required this.outflowCategories,
    required this.inflowCategories,
    required this.assets,
    required this.openObligations,
    required this.events,
  });

  final ReportExportScope scope;
  final String scopeLabel;
  final String suggestedBaseFileName;
  final ReportLens lens;
  final PeriodFlowReport periodReport;
  final List<TrendPoint> trendPoints;
  final PointInTimeSnapshot snapshot;
  final List<ExportCategoryRow> outflowCategories;
  final List<ExportCategoryRow> inflowCategories;
  final List<ExportAssetRow> assets;
  final List<ExportObligationRow> openObligations;
  final List<ExportEventRow> events;
}

abstract final class ReportExportBuilder {
  static const List<String> fullMonthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> shortMonthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String formatYearMonth(int year, int month) {
    final normalized = DateTime(year, month, 1);
    final paddedMonth = normalized.month.toString().padLeft(2, '0');
    return '${normalized.year}-$paddedMonth';
  }

  static String formatShortMonthYear(int epochMilliseconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(epochMilliseconds);
    return '${shortMonthNames[date.month - 1]} ${date.year}';
  }

  static String formatShortDate(int epochMilliseconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(epochMilliseconds);
    final monthText = date.month.toString().padLeft(2, '0');
    final dayText = date.day.toString().padLeft(2, '0');
    return '${date.year}-$monthText-$dayText';
  }

  static String formatEventType(EventType type) {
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

  static String resolveCategoryPath(
    String? categoryID,
    Map<String, Category> categoriesByID,
  ) {
    if (categoryID == null) {
      return 'Uncategorized';
    }
    final segments = <String>[];
    final visitedIDs = <String>{};
    var cursor = categoriesByID[categoryID];
    while (cursor != null && visitedIDs.add(cursor.id)) {
      segments.add(cursor.name);
      final parentID = cursor.parentID;
      cursor = parentID == null ? null : categoriesByID[parentID];
    }
    return segments.isEmpty ? 'Unknown category' : segments.reversed.join(' → ');
  }

  static List<ExportCategoryRow> buildCategoryRows({
    required List<FlowItem> items,
    required Map<String, Category> categoriesByID,
    required int totalScopeAmountRp,
  }) {
    final rows = <ExportCategoryRow>[];

    void appendLevel({
      required String? drillCategoryID,
      required String pathPrefix,
      required Set<String> visitedCategoryIDs,
    }) {
      final slices = CategoryRollupEngine.rollup(
        items: items,
        categoriesByID: categoriesByID,
        drillCategoryID: drillCategoryID,
      );
      for (final slice in slices) {
        final displayPath = '$pathPrefix${slice.name}';
        final sharePercent = totalScopeAmountRp > 0
            ? (slice.amountRp * 100.0) / totalScopeAmountRp
            : slice.sharePercent;
        rows.add(
          ExportCategoryRow(
            categoryPath: displayPath,
            amountRp: slice.amountRp,
            sharePercent: sharePercent,
            eventCount: slice.eventIDs.length,
          ),
        );

        final sliceCategoryID = slice.categoryID;
        if (slice.hasChildren &&
            !slice.isGeneric &&
            sliceCategoryID != null &&
            visitedCategoryIDs.add(sliceCategoryID)) {
          appendLevel(
            drillCategoryID: sliceCategoryID,
            pathPrefix: '$displayPath → ',
            visitedCategoryIDs: visitedCategoryIDs,
          );
        }
      }
    }

    appendLevel(
      drillCategoryID: null,
      pathPrefix: '',
      visitedCategoryIDs: <String>{},
    );
    return List.unmodifiable(rows);
  }

  static ReportExportBundle build({
    required LedgerData ledger,
    required ReportExportScope scope,
    required int selectedYear,
    required int selectedMonth,
    required int trendMonthCount,
    required ReportLens lens,
  }) {
    late final DateRange scopeRange;
    late final String scopeLabel;
    late final String suggestedBaseFileName;
    late final List<TrendPoint> trendPoints;

    switch (scope) {
      case ReportExportScope.selectedMonth:
        scopeRange = DateRange.month(selectedYear, selectedMonth);
        final normalizedDate = DateTime(selectedYear, selectedMonth, 1);
        scopeLabel =
            '${fullMonthNames[normalizedDate.month - 1]} ${normalizedDate.year}';
        suggestedBaseFileName =
            'money_manager_${formatYearMonth(selectedYear, selectedMonth)}';
        trendPoints = const [];

      case ReportExportScope.trendWindow:
        final buckets = DateRange.monthlyBuckets(
          selectedYear,
          selectedMonth - (trendMonthCount - 1),
          trendMonthCount,
        );
        scopeRange = DateRange(
          startMilliseconds: buckets.first.startMilliseconds,
          endMilliseconds: buckets.last.endMilliseconds,
        );
        final startLabel =
            formatShortMonthYear(buckets.first.startMilliseconds);
        final endLabel = formatShortMonthYear(buckets.last.startMilliseconds);
        scopeLabel = 'Last $trendMonthCount Months ($startLabel – $endLabel)';
        suggestedBaseFileName =
            'money_manager_${trendMonthCount}m_${formatYearMonth(selectedYear, selectedMonth)}';
        trendPoints = TrendReportBuilder.build(
          ledger,
          buckets,
          lens: lens,
        ).points;

      case ReportExportScope.allTime:
        scopeLabel = 'All Time';
        suggestedBaseFileName = 'money_manager_all_time';
        if (ledger.events.isEmpty) {
          scopeRange = DateRange.month(selectedYear, selectedMonth);
          trendPoints = const [];
        } else {
          var earliestOccurredAt = ledger.events.first.occurredAt;
          var latestOccurredAt = ledger.events.first.occurredAt;
          for (final event in ledger.events) {
            if (event.occurredAt < earliestOccurredAt) {
              earliestOccurredAt = event.occurredAt;
            }
            if (event.occurredAt > latestOccurredAt) {
              latestOccurredAt = event.occurredAt;
            }
          }
          scopeRange = DateRange(
            startMilliseconds: earliestOccurredAt,
            endMilliseconds: latestOccurredAt + 1,
          );
          final startDate =
              DateTime.fromMillisecondsSinceEpoch(earliestOccurredAt);
          final endDate =
              DateTime.fromMillisecondsSinceEpoch(latestOccurredAt);
          final monthSpan = (endDate.year - startDate.year) * 12 +
              (endDate.month - startDate.month) +
              1;
          final buckets = DateRange.monthlyBuckets(
            startDate.year,
            startDate.month,
            monthSpan,
          );
          trendPoints = TrendReportBuilder.build(
            ledger,
            buckets,
            lens: lens,
          ).points;
        }
    }

    final periodReport = PeriodFlowReportBuilder.build(
      ledger,
      scopeRange,
      lens: lens,
    );
    final snapshot = SnapshotProjector.project(ledger);
    final obligationsReport = OpenObligationsReportBuilder.build(ledger);

    final outflowCategories = buildCategoryRows(
      items: periodReport.outflowItems,
      categoriesByID: ledger.allCategoriesByID,
      totalScopeAmountRp: periodReport.totalOutflowsRp,
    );
    final inflowCategories = buildCategoryRows(
      items: periodReport.inflowItems,
      categoriesByID: ledger.allCategoriesByID,
      totalScopeAmountRp: periodReport.totalInflowsRp,
    );

    final notesByEventID = <String, List<JournalEntry>>{};
    for (final entry in ledger.journalEntries) {
      final eventID = entry.eventID;
      if (eventID == null) continue;
      notesByEventID.putIfAbsent(eventID, () => []).add(entry);
    }

    final scopedEvents = ledger.events
        .where((event) => scopeRange.contains(event.occurredAt))
        .toList()
      ..sort((firstEvent, secondEvent) {
        final byTime = secondEvent.occurredAt.compareTo(firstEvent.occurredAt);
        return byTime != 0
            ? byTime
            : secondEvent.createdAt.compareTo(firstEvent.createdAt);
      });

    final eventRows = scopedEvents.map((event) {
      final eventNotes = notesByEventID[event.id];
      String joinedNotes = '';
      if (eventNotes != null && eventNotes.isNotEmpty) {
        final sortedNotes = List<JournalEntry>.of(eventNotes)
          ..sort((firstNote, secondNote) =>
              firstNote.occurredAt.compareTo(secondNote.occurredAt));
        joinedNotes = sortedNotes.map((note) => note.content.trim()).join('; ');
      }
      final fromAssetName = event.fromAssetID == null
          ? ''
          : (ledger.assetsByID[event.fromAssetID!]?.name ?? 'Unknown asset');
      final toAssetName = event.toAssetID == null
          ? ''
          : (ledger.assetsByID[event.toAssetID!]?.name ?? 'Unknown asset');
      final obligationName = event.obligationID == null
          ? ''
          : (ledger.obligationsByID[event.obligationID!]?.name ??
              'Unknown obligation');

      return ExportEventRow(
        dateLabel: formatShortDate(event.occurredAt),
        typeLabel: formatEventType(event.type),
        title: event.title ?? formatEventType(event.type),
        amountRp: event.amountRp,
        categoryPath: event.categoryID == null
            ? ''
            : resolveCategoryPath(event.categoryID, ledger.allCategoriesByID),
        fromAssetName: fromAssetName,
        toAssetName: toAssetName,
        obligationName: obligationName,
        notes: joinedNotes,
      );
    }).toList(growable: false);

    final assetRows = ledger.assets
        .where((asset) => !asset.isArchived)
        .map((asset) {
          return ExportAssetRow(
            name: asset.name,
            typeLabel:
                asset.type == AssetType.account ? 'Account' : 'Investment',
            categoryPath: asset.categoryID == null
                ? ''
                : resolveCategoryPath(
                    asset.categoryID,
                    ledger.allCategoriesByID,
                  ),
            balanceRp: snapshot.assetBalancesRp[asset.id] ?? 0,
            isArchived: asset.isArchived,
          );
        })
        .toList(growable: false);

    final obligationRows = [
      for (final summary in obligationsReport.owedToMe)
        ExportObligationRow(
          name: summary.obligation.name,
          directionLabel: 'Owed To Me',
          counterparty: summary.obligation.counterparty ?? '',
          remainingRp: summary.remainingRp,
          totalCreatedRp: summary.totalCreatedRp,
        ),
      for (final summary in obligationsReport.owedByMe)
        ExportObligationRow(
          name: summary.obligation.name,
          directionLabel: 'Owed By Me',
          counterparty: summary.obligation.counterparty ?? '',
          remainingRp: summary.remainingRp,
          totalCreatedRp: summary.totalCreatedRp,
        ),
    ];

    return ReportExportBundle(
      scope: scope,
      scopeLabel: scopeLabel,
      suggestedBaseFileName: suggestedBaseFileName,
      lens: lens,
      periodReport: periodReport,
      trendPoints: List.unmodifiable(trendPoints),
      snapshot: snapshot,
      outflowCategories: outflowCategories,
      inflowCategories: inflowCategories,
      assets: List.unmodifiable(assetRows),
      openObligations: List.unmodifiable(obligationRows),
      events: List.unmodifiable(eventRows),
    );
  }
}

abstract final class ReportMarkdownFormatter {
  static String escapeCell(String value) {
    return value
        .replaceAll('\r\n', ' ')
        .replaceAll('\r', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('|', '\\|')
        .trim();
  }

  static String formatLensSummary(ReportLens lens) {
    final refundText = lens.refundMode == RefundMode.grossIgnoreRefunds
        ? 'Gross Spending (ignore refunds)'
        : 'Net of Refunds';
    final debtText = switch (lens.debtMode) {
      DebtMode.paidInstallments => 'Paid Installments',
      DebtMode.discretionaryOnly => 'Discretionary Only',
      DebtMode.committedDebtCreation => 'Committed Debt',
    };
    final flags = <String>[
      'Refunds: $refundText',
      'Debt: $debtText',
      if (lens.includeTemporaryExpenses) 'Temporary Expenses: Included',
      if (lens.includeInvestmentConversions) 'Investment Conversions: Included',
      if (lens.includeAssetValuationChanges) 'Asset Valuation Changes: Included',
    ];
    return flags.join(' • ');
  }

  static String format(ReportExportBundle bundle) {
    final buffer = StringBuffer();
    final report = bundle.periodReport;
    final snapshot = bundle.snapshot;
    final ratioText = report.spendToIncomePercent == null
        ? '—'
        : '${report.spendToIncomePercent!.toStringAsFixed(1)}%';

    buffer.writeln('# Financial Report — ${bundle.scopeLabel}');
    buffer.writeln();
    buffer.writeln('Lenses: ${formatLensSummary(bundle.lens)}');
    buffer.writeln();

    buffer.writeln('## Summary');
    buffer.writeln();
    buffer.writeln('| Metric | Value |');
    buffer.writeln('| :--- | ---: |');
    buffer.writeln(
      '| Total Inflows | ${RupiahFormatter.format(report.totalInflowsRp)} |',
    );
    buffer.writeln(
      '| Total Outflows | ${RupiahFormatter.format(report.totalOutflowsRp)} |',
    );
    buffer.writeln(
      '| Net Flow | ${RupiahFormatter.format(report.netFlowRp)} |',
    );
    buffer.writeln('| Spend / Income | $ratioText |');
    if (report.temporaryExpenseNoteRp > 0) {
      buffer.writeln(
        '| Fronted Temporary Expenses (excluded from spending) | ${RupiahFormatter.format(report.temporaryExpenseNoteRp)} |',
      );
    }
    if (report.grossOutflowsBeforeRefundsRp != report.totalOutflowsRp) {
      buffer.writeln(
        '| Gross Pre-Refund Outflows | ${RupiahFormatter.format(report.grossOutflowsBeforeRefundsRp)} |',
      );
    }
    buffer.writeln(
      '| Current Net Worth (as of export) | ${RupiahFormatter.format(snapshot.currentNetWorthRp)} |',
    );
    buffer.writeln(
      '| Projected Net Worth (as of export) | ${RupiahFormatter.format(snapshot.projectedNetWorthRp)} |',
    );
    buffer.writeln();

    if (bundle.trendPoints.isNotEmpty) {
      buffer.writeln('## Monthly Trend');
      buffer.writeln();
      buffer.writeln(
        '| Month | Inflows | Outflows | Net Flow | Spend / Income | Current Net Worth | Projected Net Worth |',
      );
      buffer.writeln('| :--- | ---: | ---: | ---: | ---: | ---: | ---: |');
      for (final point in bundle.trendPoints) {
        final date = DateTime.fromMillisecondsSinceEpoch(
          point.range.startMilliseconds,
        );
        final monthLabel =
            ReportExportBuilder.formatYearMonth(date.year, date.month);
        final pointRatio = point.spendToIncomePercent == null
            ? '—'
            : '${point.spendToIncomePercent!.toStringAsFixed(1)}%';
        buffer.writeln(
          '| $monthLabel | ${RupiahFormatter.format(point.inflowsRp)} | '
          '${RupiahFormatter.format(point.outflowsRp)} | '
          '${RupiahFormatter.format(point.netFlowRp)} | '
          '$pointRatio | '
          '${RupiahFormatter.format(point.currentNetWorthRp)} | '
          '${RupiahFormatter.format(point.projectedNetWorthRp)} |',
        );
      }
      buffer.writeln();
    }

    appendCategorySection(
      buffer,
      heading: 'Outflows by Category',
      rows: bundle.outflowCategories,
      emptyMessage: 'No outflow categories in this scope.',
    );
    appendCategorySection(
      buffer,
      heading: 'Inflows by Category',
      rows: bundle.inflowCategories,
      emptyMessage: 'No inflow categories in this scope.',
    );

    buffer.writeln('## Assets & Investments');
    buffer.writeln();
    if (bundle.assets.isEmpty) {
      buffer.writeln('No active assets.');
    } else {
      buffer.writeln('| Asset | Type | Category | Balance |');
      buffer.writeln('| :--- | :--- | :--- | ---: |');
      for (final asset in bundle.assets) {
        buffer.writeln(
          '| ${escapeCell(asset.name)} | ${asset.typeLabel} | '
          '${escapeCell(asset.categoryPath)} | '
          '${RupiahFormatter.format(asset.balanceRp)} |',
        );
      }
    }
    buffer.writeln();

    buffer.writeln('## Open Obligations');
    buffer.writeln();
    if (bundle.openObligations.isEmpty) {
      buffer.writeln('No open obligations.');
    } else {
      buffer.writeln(
        '| Obligation | Direction | Counterparty | Remaining | Total |',
      );
      buffer.writeln('| :--- | :--- | :--- | ---: | ---: |');
      for (final obligation in bundle.openObligations) {
        buffer.writeln(
          '| ${escapeCell(obligation.name)} | ${obligation.directionLabel} | '
          '${escapeCell(obligation.counterparty)} | '
          '${RupiahFormatter.format(obligation.remainingRp)} | '
          '${RupiahFormatter.format(obligation.totalCreatedRp)} |',
        );
      }
    }
    buffer.writeln();

    buffer.writeln('## Events (${bundle.events.length})');
    buffer.writeln();
    if (bundle.events.isEmpty) {
      buffer.writeln('No events in this scope.');
    } else {
      buffer.writeln(
        '| Date | Type | Title | Amount | Category | From | To | Obligation | Notes |',
      );
      buffer.writeln(
        '| :--- | :--- | :--- | ---: | :--- | :--- | :--- | :--- | :--- |',
      );
      for (final event in bundle.events) {
        buffer.writeln(
          '| ${event.dateLabel} | ${event.typeLabel} | '
          '${escapeCell(event.title)} | ${RupiahFormatter.format(event.amountRp)} | '
          '${escapeCell(event.categoryPath)} | ${escapeCell(event.fromAssetName)} | '
          '${escapeCell(event.toAssetName)} | ${escapeCell(event.obligationName)} | '
          '${escapeCell(event.notes)} |',
        );
      }
    }

    return buffer.toString();
  }

  static void appendCategorySection(
    StringBuffer buffer, {
    required String heading,
    required List<ExportCategoryRow> rows,
    required String emptyMessage,
  }) {
    buffer.writeln('## $heading');
    buffer.writeln();
    if (rows.isEmpty) {
      buffer.writeln(emptyMessage);
      buffer.writeln();
      return;
    }
    buffer.writeln('| Category | Amount | Share | Events |');
    buffer.writeln('| :--- | ---: | ---: | ---: |');
    for (final row in rows) {
      buffer.writeln(
        '| ${escapeCell(row.categoryPath)} | '
        '${RupiahFormatter.format(row.amountRp)} | '
        '${row.sharePercent.toStringAsFixed(1)}% | '
        '${row.eventCount} |',
      );
    }
    buffer.writeln();
  }
}
