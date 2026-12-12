import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;
import 'package:uuid/uuid.dart';

import '../../../core/result/result.dart';
import '../../../domain/entities/asset.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/financial_event.dart';
import '../../../domain/entities/journal_entry.dart';
import '../../../domain/entities/ledger_data.dart';
import '../../../domain/entities/obligation.dart';
import '../../../domain/reports/open_obligations_report.dart';
import '../../../domain/reports/period_resolver.dart';
import '../../../domain/reports/snapshot_projector.dart';
import '../../../domain/repositories/ledger_repository.dart';
import '../../../domain/validators/event_validator.dart';

enum LedgerSection {
  events,
  assets,
  obligations,
  categories,
}

enum AssetBalanceUpdateMode {
  valuationEvent,
  adjustmentEvent,
  directCorrection,
}

class CategoryDeleteImpact {
  const CategoryDeleteImpact({
    required this.directSubcategoryCount,
    required this.totalDescendantCount,
    required this.directEventCount,
    required this.subtreeEventCount,
    required this.assetAndObligationCount,
    required this.parentCategoryName,
  });

  final int directSubcategoryCount;
  final int totalDescendantCount;
  final int directEventCount;
  final int subtreeEventCount;
  final int assetAndObligationCount;
  final String? parentCategoryName;
}

class LedgerViewModel extends ChangeNotifier {
  LedgerViewModel({
    required this.ledgerRepository,
    Uuid? uuidGenerator,
    int Function()? clockMilliseconds,
  })  : uuidGenerator = uuidGenerator ?? const Uuid(),
        clockMilliseconds = clockMilliseconds ?? defaultClockMilliseconds {
    subscription = ledgerRepository.watchLedgerData().listen(
          applyLedgerData,
          onError: handleLedgerError,
        );
  }

  static int defaultClockMilliseconds() => DateTime.now().millisecondsSinceEpoch;

  final LedgerRepository ledgerRepository;
  final Uuid uuidGenerator;
  final int Function() clockMilliseconds;
  StreamSubscription<LedgerData>? subscription;

  bool isLoading = true;
  String? errorMessage;
  LedgerSection activeSection = LedgerSection.events;
  String searchQuery = '';
  EventType? filterEventType;
  String? selectedEventID;

  LedgerData ledger = LedgerData.empty();
  PointInTimeSnapshot snapshot = SnapshotProjector.project(LedgerData.empty());
  OpenObligationsReport obligationsReport =
      OpenObligationsReportBuilder.build(LedgerData.empty());
  List<FinancialEvent> filteredEvents = const [];
  Map<String, String> categoryPathLabelsByID = const {};

  FinancialEvent? get selectedEvent =>
      selectedEventID == null ? null : ledger.eventsByID[selectedEventID!];

  void handleLedgerError(Object error) {
    isLoading = false;
    errorMessage = error.toString();
    notifyListeners();
  }

  void applyLedgerData(LedgerData updatedLedger) {
    ledger = updatedLedger;
    snapshot = SnapshotProjector.project(updatedLedger);
    obligationsReport = OpenObligationsReportBuilder.build(
      updatedLedger,
      includeClosed: true,
    );
    categoryPathLabelsByID = buildCategoryPathCache(updatedLedger);
    if (selectedEventID != null &&
        !updatedLedger.eventsByID.containsKey(selectedEventID)) {
      selectedEventID = null;
    }
    rebuildFilteredEvents();
    isLoading = false;
    errorMessage = null;
    notifyListeners();
  }

  void selectSection(LedgerSection section) {
    if (activeSection == section) return;
    activeSection = section;
    notifyListeners();
  }

  void updateSearchQuery(String query) {
    if (searchQuery == query) return;
    searchQuery = query;
    rebuildFilteredEvents();
    notifyListeners();
  }

  void selectEventTypeFilter(EventType? eventType) {
    if (filterEventType == eventType) return;
    filterEventType = eventType;
    rebuildFilteredEvents();
    notifyListeners();
  }

  void selectEvent(String? eventID) {
    if (selectedEventID == eventID) return;
    selectedEventID = eventID;
    notifyListeners();
  }

  void rebuildFilteredEvents() {
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final matchingEvents = ledger.events.where((event) {
      if (filterEventType != null && event.type != filterEventType) {
        return false;
      }
      if (normalizedQuery.isEmpty) {
        return true;
      }
      final titleText = (event.title ?? '').toLowerCase();
      final typeText = event.type.databaseValue.toLowerCase();
      final categoryText = categoryPathLabel(event.categoryID).toLowerCase();
      final fromAssetText = assetName(event.fromAssetID).toLowerCase();
      final toAssetText = assetName(event.toAssetID).toLowerCase();
      return titleText.contains(normalizedQuery) ||
          typeText.contains(normalizedQuery) ||
          categoryText.contains(normalizedQuery) ||
          fromAssetText.contains(normalizedQuery) ||
          toAssetText.contains(normalizedQuery);
    }).toList();

    matchingEvents.sort((firstEvent, secondEvent) {
      final byTime = secondEvent.occurredAt.compareTo(firstEvent.occurredAt);
      return byTime != 0
          ? byTime
          : secondEvent.createdAt.compareTo(firstEvent.createdAt);
    });
    filteredEvents = List.unmodifiable(matchingEvents);
  }

  List<JournalEntry> entriesForEvent(String eventID) {
    return ledger.journalEntries
        .where((entry) => entry.eventID == eventID)
        .toList(growable: false);
  }

  List<JournalEntry> entriesForAsset(String assetID) {
    return ledger.journalEntries
        .where((entry) => entry.assetID == assetID)
        .toList(growable: false);
  }

  List<JournalEntry> entriesForObligation(String obligationID) {
    return ledger.journalEntries
        .where((entry) => entry.obligationID == obligationID)
        .toList(growable: false);
  }

  Map<String, String> buildCategoryPathCache(LedgerData targetLedger) {
    final cache = <String, String>{};
    final allCategories = [
      ...targetLedger.deletedCategories,
      ...targetLedger.categories,
    ];
    for (final category in allCategories) {
      final segments = <String>[];
      final visitedIDs = <String>{};
      Category? cursor = category;
      while (cursor != null && visitedIDs.add(cursor.id)) {
        segments.add(cursor.name);
        final parentID = cursor.parentID;
        cursor =
            parentID == null ? null : targetLedger.allCategoriesByID[parentID];
      }
      cache[category.id] =
          segments.isEmpty ? 'Unknown category' : segments.reversed.join(' → ');
    }
    return Map.unmodifiable(cache);
  }

  String categoryPathLabel(String? categoryID) {
    if (categoryID == null) return 'Uncategorized';
    return categoryPathLabelsByID[categoryID] ?? 'Unknown category';
  }

  String assetName(String? assetID) {
    if (assetID == null) return '';
    return ledger.assetsByID[assetID]?.name ?? 'Unknown asset';
  }

  String obligationName(String? obligationID) {
    if (obligationID == null) return '';
    return ledger.obligationsByID[obligationID]?.name ?? 'Unknown obligation';
  }

  int remainingObligationRp(String obligationID) {
    return snapshot.obligationBalancesRp[obligationID] ?? 0;
  }

  int remainingRefundableRp(
    String targetEventID, {
    String? excludingEventID,
  }) {
    final targetEvent = ledger.eventsByID[targetEventID];
    if (targetEvent == null) return 0;
    if (excludingEventID == null) {
      final refundedByTarget =
          PeriodResolver.refundedAmountByTargetEventID(ledger);
      final refundedRp = refundedByTarget[targetEventID] ?? 0;
      return (targetEvent.amountRp - refundedRp).clamp(0, targetEvent.amountRp);
    }

    var otherRefundsTotalRp = 0;
    for (final existingEvent in ledger.events) {
      if (existingEvent.type == EventType.refund &&
          existingEvent.relatedEventID == targetEventID &&
          existingEvent.id != excludingEventID) {
        otherRefundsTotalRp += existingEvent.amountRp;
      }
    }
    return (targetEvent.amountRp - otherRefundsTotalRp)
        .clamp(0, targetEvent.amountRp);
  }

  String generateID() => uuidGenerator.v4();

  Future<Result<FinancialEvent>> saveEvent(
    FinancialEvent event, {
    String? initialJournalContent,
  }) async {
    final saveResult = await ledgerRepository.saveEvent(event);
    if (saveResult is Ok<FinancialEvent> &&
        initialJournalContent != null &&
        initialJournalContent.trim().isNotEmpty) {
      final now = clockMilliseconds();
      await ledgerRepository.saveJournalEntry(
        JournalEntry(
          id: uuidGenerator.v4(),
          content: initialJournalContent.trim(),
          occurredAt: event.occurredAt,
          eventID: saveResult.value.id,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    if (saveResult is Ok<FinancialEvent>) {
      selectedEventID = saveResult.value.id;
      notifyListeners();
    }
    return saveResult;
  }

  Future<Result<FinancialEvent>> saveReimbursementWithTip({
    required FinancialEvent reimbursementDraft,
    required String? tipCategoryID,
    String? initialJournalContent,
  }) async {
    final obligationID = reimbursementDraft.obligationID;
    final remainingRp =
        obligationID == null ? 0 : remainingObligationRp(obligationID);
    if (reimbursementDraft.type != EventType.reimbursement ||
        remainingRp <= 0 ||
        reimbursementDraft.amountRp <= remainingRp) {
      return saveEvent(
        reimbursementDraft,
        initialJournalContent: initialJournalContent,
      );
    }

    final tipAmountRp = reimbursementDraft.amountRp - remainingRp;
    if (tipCategoryID == null) {
      return const Err('Select a category for the tip income event.');
    }

    final reimbursementEvent = reimbursementDraft.copyWith(amountRp: remainingRp);
    final baseTitle = reimbursementDraft.title?.trim() ?? '';
    final fallbackObligationName = obligationName(obligationID).trim();
    final tipTitle = baseTitle.isNotEmpty
        ? '$baseTitle (Tip)'
        : fallbackObligationName.isNotEmpty
            ? '$fallbackObligationName Tip'
            : 'Reimbursement Tip';

    final tipIncomeEvent = FinancialEvent(
      id: generateID(),
      type: EventType.income,
      amountRp: tipAmountRp,
      occurredAt: reimbursementDraft.occurredAt,
      title: tipTitle,
      toAssetID: reimbursementDraft.toAssetID,
      categoryID: tipCategoryID,
      createdAt: reimbursementDraft.createdAt,
      updatedAt: reimbursementDraft.updatedAt,
    );

    final reimbursementValidation =
        EventValidator.validate(reimbursementEvent, ledger);
    if (reimbursementValidation is Err<void>) {
      return Err(
        reimbursementValidation.message,
        reimbursementValidation.cause,
      );
    }

    final tipValidation = EventValidator.validate(tipIncomeEvent, ledger);
    if (tipValidation is Err<void>) {
      return Err(tipValidation.message, tipValidation.cause);
    }

    final reimbursementResult = await saveEvent(
      reimbursementEvent,
      initialJournalContent: initialJournalContent,
    );
    if (reimbursementResult is Err<FinancialEvent>) {
      return reimbursementResult;
    }

    final tipResult = await ledgerRepository.saveEvent(tipIncomeEvent);
    if (tipResult is Err<FinancialEvent>) {
      return Err(tipResult.message, tipResult.cause);
    }

    selectedEventID = reimbursementEvent.id;
    notifyListeners();
    return reimbursementResult;
  }

  Future<Result<void>> deleteEvent(String eventID) async {
    final result = await ledgerRepository.softDeleteEvent(
      eventID,
      deletedAtMilliseconds: clockMilliseconds(),
    );
    if (result is Ok<void> && selectedEventID == eventID) {
      selectedEventID = null;
      notifyListeners();
    }
    return result;
  }

  Future<Result<Asset>> saveAsset(Asset asset) {
    return ledgerRepository.saveAsset(asset);
  }

  Future<Result<Asset>> saveAssetWithBalanceUpdate({
    required Asset existingAsset,
    required Asset updatedAsset,
    required int targetBalanceRp,
    required AssetBalanceUpdateMode updateMode,
  }) async {
    final currentBalanceRp =
        snapshot.assetBalancesRp[existingAsset.id] ?? existingAsset.initialBalanceRp;
    final deltaRp = targetBalanceRp - currentBalanceRp;

    if (deltaRp == 0) {
      return ledgerRepository.saveAsset(
        updatedAsset.copyWith(initialBalanceRp: existingAsset.initialBalanceRp),
      );
    }

    if (updateMode == AssetBalanceUpdateMode.directCorrection) {
      return ledgerRepository.saveAsset(
        updatedAsset.copyWith(
          initialBalanceRp: existingAsset.initialBalanceRp + deltaRp,
        ),
      );
    }

    final assetResult = await ledgerRepository.saveAsset(
      updatedAsset.copyWith(initialBalanceRp: existingAsset.initialBalanceRp),
    );
    if (assetResult is Err<Asset>) {
      return assetResult;
    }

    final now = clockMilliseconds();
    final isValuationEvent =
        updateMode == AssetBalanceUpdateMode.valuationEvent &&
            updatedAsset.type == AssetType.investment;
    final EventType eventType;
    final String eventTitle;
    if (isValuationEvent) {
      eventType = deltaRp > 0
          ? EventType.assetAppreciation
          : EventType.assetDepreciation;
      eventTitle = deltaRp > 0
          ? '${updatedAsset.name.trim()} Appreciation'
          : '${updatedAsset.name.trim()} Depreciation';
    } else {
      eventType = EventType.adjustment;
      eventTitle = '${updatedAsset.name.trim()} Balance Adjustment';
    }

    final safeCategoryID = updatedAsset.categoryID != null &&
            ledger.categoriesByID.containsKey(updatedAsset.categoryID)
        ? updatedAsset.categoryID
        : null;

    final generatedEvent = FinancialEvent(
      id: generateID(),
      type: eventType,
      amountRp: deltaRp.abs(),
      occurredAt: now,
      title: eventTitle,
      fromAssetID: deltaRp < 0 ? updatedAsset.id : null,
      toAssetID: deltaRp > 0 ? updatedAsset.id : null,
      categoryID: safeCategoryID,
      createdAt: now,
      updatedAt: now,
    );

    final eventResult = await ledgerRepository.saveEvent(generatedEvent);
    if (eventResult is Err<FinancialEvent>) {
      return Err(eventResult.message, eventResult.cause);
    }
    return assetResult;
  }

  Future<Result<Asset>> toggleArchiveAsset(Asset asset) {
    return ledgerRepository.saveAsset(
      asset.copyWith(
        isArchived: !asset.isArchived,
        updatedAt: clockMilliseconds(),
      ),
    );
  }

  Future<Result<Obligation>> saveObligation(Obligation obligation) {
    return ledgerRepository.saveObligation(obligation);
  }

  Future<Result<Obligation>> toggleCloseObligation(Obligation obligation) {
    return ledgerRepository.saveObligation(
      obligation.copyWith(
        isClosed: !obligation.isClosed,
        updatedAt: clockMilliseconds(),
      ),
    );
  }

  Future<Result<Category>> saveCategory(Category category) {
    return ledgerRepository.saveCategory(category);
  }

  Future<Result<Category>> toggleArchiveCategory(Category category) {
    return ledgerRepository.saveCategory(
      category.copyWith(
        isArchived: !category.isArchived,
        updatedAt: clockMilliseconds(),
      ),
    );
  }

  CategoryDeleteImpact inspectCategoryDeleteImpact(String categoryID) {
    final targetCategory = ledger.categoriesByID[categoryID];
    final childrenByParent = <String, List<Category>>{};
    for (final category in ledger.categories) {
      final parentID = category.parentID;
      if (parentID != null) {
        childrenByParent.putIfAbsent(parentID, () => []).add(category);
      }
    }

    final directSubcategories = childrenByParent[categoryID] ?? const [];
    final subtreeCategoryIDs = <String>{categoryID};
    final traversalQueue = <String>[categoryID];
    while (traversalQueue.isNotEmpty) {
      final currentID = traversalQueue.removeLast();
      final childCategories = childrenByParent[currentID];
      if (childCategories == null) continue;
      for (final childCategory in childCategories) {
        if (subtreeCategoryIDs.add(childCategory.id)) {
          traversalQueue.add(childCategory.id);
        }
      }
    }

    var directEventCount = 0;
    var subtreeEventCount = 0;
    for (final event in ledger.events) {
      if (event.categoryID == categoryID) {
        directEventCount++;
      }
      if (event.categoryID != null &&
          subtreeCategoryIDs.contains(event.categoryID)) {
        subtreeEventCount++;
      }
    }

    var assetAndObligationCount = 0;
    for (final asset in ledger.assets) {
      if (asset.categoryID != null &&
          subtreeCategoryIDs.contains(asset.categoryID)) {
        assetAndObligationCount++;
      }
    }
    for (final obligation in ledger.obligations) {
      if (obligation.categoryID != null &&
          subtreeCategoryIDs.contains(obligation.categoryID)) {
        assetAndObligationCount++;
      }
    }

    final parentID = targetCategory?.parentID;
    final parentCategoryName =
        parentID == null ? null : ledger.categoriesByID[parentID]?.name;

    return CategoryDeleteImpact(
      directSubcategoryCount: directSubcategories.length,
      totalDescendantCount: subtreeCategoryIDs.length - 1,
      directEventCount: directEventCount,
      subtreeEventCount: subtreeEventCount,
      assetAndObligationCount: assetAndObligationCount,
      parentCategoryName: parentCategoryName,
    );
  }

  Future<Result<void>> deleteCategory(
    String categoryID, {
    bool deleteSubcategories = false,
  }) {
    return ledgerRepository.softDeleteCategory(
      categoryID,
      deleteSubcategories: deleteSubcategories,
      deletedAtMilliseconds: clockMilliseconds(),
    );
  }

  Future<Result<JournalEntry>> addJournalEntry({
    required String content,
    String? eventID,
    String? assetID,
    String? obligationID,
  }) {
    final now = clockMilliseconds();
    return ledgerRepository.saveJournalEntry(
      JournalEntry(
        id: uuidGenerator.v4(),
        content: content.trim(),
        occurredAt: now,
        eventID: eventID,
        assetID: assetID,
        obligationID: obligationID,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<Result<void>> deleteJournalEntry(String entryID) {
    return ledgerRepository.softDeleteJournalEntry(
      entryID,
      deletedAtMilliseconds: clockMilliseconds(),
    );
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }
}
