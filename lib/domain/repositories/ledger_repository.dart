import '../../core/result/result.dart';
import '../entities/asset.dart';
import '../entities/category.dart';
import '../entities/financial_event.dart';
import '../entities/journal_entry.dart';
import '../entities/ledger_data.dart';
import '../entities/obligation.dart';

abstract class LedgerRepository {
  Future<LedgerData> getLedgerData();

  Stream<LedgerData> watchLedgerData();

  Future<Result<Category>> saveCategory(Category category);

  Future<Result<void>> softDeleteCategory(
    String id, {
    int? deletedAtMilliseconds,
  });

  Future<Result<Asset>> saveAsset(Asset asset);

  Future<Result<void>> softDeleteAsset(
    String id, {
    int? deletedAtMilliseconds,
  });

  Future<Result<Obligation>> saveObligation(Obligation obligation);

  Future<Result<void>> softDeleteObligation(
    String id, {
    int? deletedAtMilliseconds,
  });

  Future<Result<FinancialEvent>> saveEvent(FinancialEvent event);

  Future<Result<void>> softDeleteEvent(
    String id, {
    int? deletedAtMilliseconds,
  });

  Future<Result<JournalEntry>> saveJournalEntry(JournalEntry entry);

  Future<Result<void>> softDeleteJournalEntry(
    String id, {
    int? deletedAtMilliseconds,
  });

  Future<String?> getLocalMeta(String key);

  Future<void> setLocalMeta(String key, String value);

  Future<void> deleteLocalMeta(String key);
}
