import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;

import '../../../domain/entities/category.dart';
import '../../../domain/entities/financial_event.dart';
import '../../../domain/entities/ledger_data.dart';
import '../../../domain/reports/category_rollup.dart';
import '../../../domain/reports/open_obligations_report.dart';
import '../../../domain/reports/period_flow_report.dart';
import '../../../domain/reports/period_resolver.dart';
import '../../../domain/reports/report_export_data.dart';
import '../../../domain/reports/report_lens.dart';
import '../../../domain/reports/snapshot_projector.dart';
import '../../../domain/reports/trend_report.dart';
import '../../../domain/repositories/ledger_repository.dart';

enum ReportSection {
  monthlyOverview,
  trends,
  netWorth,
}

enum FlowTab {
  outflows,
  inflows,
}

class ReportsViewModel extends ChangeNotifier {
  ReportsViewModel({
    required this.ledgerRepository,
    DateTime Function()? nowProvider,
  }) : nowProvider = nowProvider ?? DateTime.now {
    final now = this.nowProvider();
    selectedYear = now.year;
    selectedMonth = now.month;
    subscription = ledgerRepository.watchLedgerData().listen(
          applyLedgerData,
          onError: handleLedgerError,
        );
  }

  final LedgerRepository ledgerRepository;
  final DateTime Function() nowProvider;
  StreamSubscription<LedgerData>? subscription;

  bool isLoading = true;
  String? errorMessage;
  ReportSection activeSection = ReportSection.monthlyOverview;
  FlowTab activeFlowTab = FlowTab.outflows;
  late int selectedYear;
  late int selectedMonth;
  ReportLens lens = const ReportLens();
  List<String> outflowDrillPath = const [];
  List<String> inflowDrillPath = const [];
  int? touchedPieIndex;
  int trendMonthCount = 6;
  String? trendFilterCategoryID;
  bool showLensControls = false;

  LedgerData ledger = LedgerData.empty();
  late PeriodFlowReport periodReport = PeriodFlowReportBuilder.build(
    ledger,
    DateRange.month(selectedYear, selectedMonth),
  );
  late TrendReport trendReport = TrendReportBuilder.build(
    ledger,
    DateRange.monthlyBuckets(selectedYear, selectedMonth - 5, 6),
  );
  PointInTimeSnapshot snapshot = SnapshotProjector.project(LedgerData.empty());
  OpenObligationsReport obligationsReport =
      OpenObligationsReportBuilder.build(LedgerData.empty());

  static const List<String> monthNames = [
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

  String get selectedMonthLabel =>
      '${monthNames[selectedMonth - 1]} $selectedYear';

  List<String> get activeDrillPath =>
      activeFlowTab == FlowTab.outflows ? outflowDrillPath : inflowDrillPath;

  String? get activeDrillCategoryID =>
      activeDrillPath.isEmpty ? null : activeDrillPath.last;

  List<CategorySlice> get activeSlices => activeFlowTab == FlowTab.outflows
      ? periodReport.outflowSlices
      : periodReport.inflowSlices;

  List<FinancialEvent> get activeDrillEvents {
    final matchingEventIDs = <String>{
      for (final slice in activeSlices) ...slice.eventIDs,
    };
    final events = <FinancialEvent>[
      for (final eventID in matchingEventIDs)
        if (ledger.eventsByID[eventID] != null) ledger.eventsByID[eventID]!,
    ];
    events.sort((firstEvent, secondEvent) =>
        secondEvent.occurredAt.compareTo(firstEvent.occurredAt));
    return List.unmodifiable(events);
  }

  List<Category> get activeCategories => ledger.categories
      .where((category) => !category.isArchived)
      .toList(growable: false);

  String categoryName(String categoryID) =>
      ledger.allCategoriesByID[categoryID]?.name ?? 'Category';

  void handleLedgerError(Object error) {
    isLoading = false;
    errorMessage = error.toString();
    notifyListeners();
  }

  void applyLedgerData(LedgerData updatedLedger) {
    ledger = updatedLedger;
    if (trendFilterCategoryID != null &&
        !updatedLedger.categoriesByID.containsKey(trendFilterCategoryID)) {
      trendFilterCategoryID = null;
    }
    outflowDrillPath = sanitizeDrillPath(outflowDrillPath, updatedLedger);
    inflowDrillPath = sanitizeDrillPath(inflowDrillPath, updatedLedger);
    recomputeProjections();
    isLoading = false;
    errorMessage = null;
    notifyListeners();
  }

  List<String> sanitizeDrillPath(List<String> path, LedgerData targetLedger) {
    final validPath = <String>[];
    for (final categoryID in path) {
      if (!targetLedger.allCategoriesByID.containsKey(categoryID)) break;
      validPath.add(categoryID);
    }
    return List.unmodifiable(validPath);
  }

  void recomputeProjections() {
    final range = DateRange.month(selectedYear, selectedMonth);
    periodReport = PeriodFlowReportBuilder.build(
      ledger,
      range,
      lens: lens,
      drillOutflowCategoryID:
          outflowDrillPath.isEmpty ? null : outflowDrillPath.last,
      drillInflowCategoryID:
          inflowDrillPath.isEmpty ? null : inflowDrillPath.last,
    );

    final startMonthIndex = selectedMonth - (trendMonthCount - 1);
    final buckets = DateRange.monthlyBuckets(
      selectedYear,
      startMonthIndex,
      trendMonthCount,
    );
    trendReport = TrendReportBuilder.build(
      ledger,
      buckets,
      lens: lens,
      filterCategoryID: trendFilterCategoryID,
    );

    snapshot = SnapshotProjector.project(ledger);
    obligationsReport = OpenObligationsReportBuilder.build(ledger);
  }

  void selectSection(ReportSection section) {
    if (activeSection == section) return;
    activeSection = section;
    touchedPieIndex = null;
    notifyListeners();
  }

  void selectFlowTab(FlowTab flowTab) {
    if (activeFlowTab == flowTab) return;
    activeFlowTab = flowTab;
    touchedPieIndex = null;
    notifyListeners();
  }

  void previousMonth() {
    final shifted = DateTime(selectedYear, selectedMonth - 1, 1);
    selectedYear = shifted.year;
    selectedMonth = shifted.month;
    touchedPieIndex = null;
    recomputeProjections();
    notifyListeners();
  }

  void nextMonth() {
    final shifted = DateTime(selectedYear, selectedMonth + 1, 1);
    selectedYear = shifted.year;
    selectedMonth = shifted.month;
    touchedPieIndex = null;
    recomputeProjections();
    notifyListeners();
  }

  void toggleLensControls() {
    showLensControls = !showLensControls;
    notifyListeners();
  }

  void updateLens(ReportLens updatedLens) {
    if (lens == updatedLens) return;
    lens = updatedLens;
    touchedPieIndex = null;
    recomputeProjections();
    notifyListeners();
  }

  void setRefundMode(RefundMode mode) =>
      updateLens(lens.copyWith(refundMode: mode));

  void setIncludeTemporaryExpenses(bool include) =>
      updateLens(lens.copyWith(includeTemporaryExpenses: include));

  void setDebtMode(DebtMode mode) => updateLens(lens.copyWith(debtMode: mode));

  void setIncludeInvestmentConversions(bool include) =>
      updateLens(lens.copyWith(includeInvestmentConversions: include));

  void setIncludeAssetValuationChanges(bool include) =>
      updateLens(lens.copyWith(includeAssetValuationChanges: include));

  void drillIntoSlice(CategorySlice slice) {
    final categoryID = slice.categoryID;
    if (categoryID == null || slice.isGeneric || !slice.hasChildren) return;

    if (activeFlowTab == FlowTab.outflows) {
      if (outflowDrillPath.contains(categoryID)) return;
      outflowDrillPath = List.unmodifiable([...outflowDrillPath, categoryID]);
    } else {
      if (inflowDrillPath.contains(categoryID)) return;
      inflowDrillPath = List.unmodifiable([...inflowDrillPath, categoryID]);
    }
    touchedPieIndex = null;
    recomputeProjections();
    notifyListeners();
  }

  void navigateDrillDepth(int depth) {
    if (depth < 0) return;
    if (activeFlowTab == FlowTab.outflows) {
      if (depth >= outflowDrillPath.length) return;
      outflowDrillPath =
          List.unmodifiable(outflowDrillPath.take(depth).toList());
    } else {
      if (depth >= inflowDrillPath.length) return;
      inflowDrillPath =
          List.unmodifiable(inflowDrillPath.take(depth).toList());
    }
    touchedPieIndex = null;
    recomputeProjections();
    notifyListeners();
  }

  void setTouchedPieIndex(int? index) {
    if (touchedPieIndex == index) return;
    touchedPieIndex = index;
    notifyListeners();
  }

  void setTrendMonthCount(int count) {
    if (trendMonthCount == count) return;
    trendMonthCount = count;
    recomputeProjections();
    notifyListeners();
  }

  void setTrendFilterCategory(String? categoryID) {
    if (trendFilterCategoryID == categoryID) return;
    trendFilterCategoryID = categoryID;
    recomputeProjections();
    notifyListeners();
  }

  ReportExportBundle buildExportBundle(ReportExportScope scope) {
    return ReportExportBuilder.build(
      ledger: ledger,
      scope: scope,
      selectedYear: selectedYear,
      selectedMonth: selectedMonth,
      trendMonthCount: trendMonthCount,
      lens: lens,
    );
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }
}
