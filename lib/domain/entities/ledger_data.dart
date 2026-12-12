import 'asset.dart';
import 'budget.dart';
import 'category.dart';
import 'financial_event.dart';
import 'journal_entry.dart';
import 'obligation.dart';

class LedgerData {
  LedgerData({
    required List<Category> categories,
    List<Category> deletedCategories = const [],
    required List<Asset> assets,
    required List<Obligation> obligations,
    required List<FinancialEvent> events,
    required List<JournalEntry> journalEntries,
    List<Budget> budgets = const [],
  })  : categories = List.unmodifiable(categories),
        deletedCategories = List.unmodifiable(deletedCategories),
        assets = List.unmodifiable(assets),
        obligations = List.unmodifiable(obligations),
        events = List.unmodifiable(events),
        journalEntries = List.unmodifiable(journalEntries),
        budgets = List.unmodifiable(budgets);

  LedgerData.empty()
      : categories = const [],
        deletedCategories = const [],
        assets = const [],
        obligations = const [],
        events = const [],
        journalEntries = const [],
        budgets = const [];

  final List<Category> categories;
  final List<Category> deletedCategories;
  final List<Asset> assets;
  final List<Obligation> obligations;
  final List<FinancialEvent> events;
  final List<JournalEntry> journalEntries;
  final List<Budget> budgets;

  late final Map<String, Category> categoriesByID = Map.unmodifiable({
    for (final category in categories) category.id: category,
  });

  // Includes soft-deleted categories so historical reports and event labels keep their original taxonomy.
  late final Map<String, Category> allCategoriesByID = Map.unmodifiable({
    for (final category in deletedCategories) category.id: category,
    for (final category in categories) category.id: category,
  });

  late final Map<String, Asset> assetsByID = Map.unmodifiable({
    for (final asset in assets) asset.id: asset,
  });

  late final Map<String, Obligation> obligationsByID = Map.unmodifiable({
    for (final obligation in obligations) obligation.id: obligation,
  });

  late final Map<String, FinancialEvent> eventsByID = Map.unmodifiable({
    for (final event in events) event.id: event,
  });
}
