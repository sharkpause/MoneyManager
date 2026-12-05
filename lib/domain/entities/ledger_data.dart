import 'asset.dart';
import 'category.dart';
import 'financial_event.dart';
import 'journal_entry.dart';
import 'obligation.dart';

class LedgerData {
  LedgerData({
    required List<Category> categories,
    required List<Asset> assets,
    required List<Obligation> obligations,
    required List<FinancialEvent> events,
    required List<JournalEntry> journalEntries,
  })  : categories = List.unmodifiable(categories),
        assets = List.unmodifiable(assets),
        obligations = List.unmodifiable(obligations),
        events = List.unmodifiable(events),
        journalEntries = List.unmodifiable(journalEntries);

  LedgerData.empty()
      : categories = const [],
        assets = const [],
        obligations = const [],
        events = const [],
        journalEntries = const [];

  final List<Category> categories;
  final List<Asset> assets;
  final List<Obligation> obligations;
  final List<FinancialEvent> events;
  final List<JournalEntry> journalEntries;

  late final Map<String, Category> categoriesByID = Map.unmodifiable({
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
