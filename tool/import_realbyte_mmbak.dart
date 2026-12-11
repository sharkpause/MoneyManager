import 'dart:io';

import 'package:money_manager/core/formatters/rupiah_formatter.dart';
import 'package:money_manager/core/result/result.dart';
import 'package:money_manager/domain/entities/asset.dart';
import 'package:money_manager/domain/entities/category.dart';
import 'package:money_manager/domain/entities/financial_event.dart';
import 'package:money_manager/domain/entities/journal_entry.dart';
import 'package:money_manager/domain/entities/ledger_data.dart';
import 'package:money_manager/domain/entities/obligation.dart';
import 'package:money_manager/domain/reports/open_obligations_report.dart';
import 'package:money_manager/domain/reports/snapshot_projector.dart';
import 'package:money_manager/domain/validators/event_validator.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

const int coreDataEpochOffsetSeconds = 978307200;
const String openingSnapshotDate = '2026-05-19';
const int iphoneInstallmentTotalRp = 22000000;

void main(List<String> arguments) {
  final inputPath =
      arguments.isNotEmpty ? arguments[0] : '20261210_174542_AD.mmbak';
  final outputPath =
      arguments.length > 1 ? arguments[1] : 'money_manager_imported.db';

  final inputFile = File(inputPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('Input file not found: $inputPath');
    exitCode = 1;
    return;
  }

  final converter = RealbyteMigrationConverter(inputPath: inputPath);
  final result = converter.convert();

  final targetFile = File(outputPath);
  writeDriftDatabaseSnapshot(targetFile, result.ledger);

  stdout.writeln('Migration complete -> ${targetFile.path}');
  stdout.writeln(
    'Imported: ${result.ledger.categories.length} categories, '
    '${result.ledger.assets.length} assets, '
    '${result.ledger.obligations.length} obligations, '
    '${result.ledger.events.length} events, '
    '${result.ledger.journalEntries.length} journal entries.',
  );
  stdout.writeln('Skipped zero-amount fee rows: ${result.skippedZeroFeeCount}');
  stdout.writeln('');
  stdout.writeln('Asset balance verification (Realbyte vs Projected):');
  for (final asset in result.ledger.assets) {
    final projectedRp = result.snapshot.assetBalancesRp[asset.id] ?? 0;
    final expectedRp = result.expectedRealbyteBalancesRp[asset.id] ?? 0;
    final status = projectedRp == expectedRp ? 'OK' : 'MISMATCH';
    stdout.writeln(
      '  [$status] ${asset.name.padRight(28)} '
      '(${asset.type.databaseValue.padRight(10)}) '
      'init=${RupiahFormatter.format(asset.initialBalanceRp).padLeft(14)}  '
      'final=${RupiahFormatter.format(projectedRp).padLeft(14)}',
    );
  }

  stdout.writeln('');
  stdout.writeln(
    'Current Net Worth:   ${RupiahFormatter.format(result.snapshot.currentNetWorthRp)}',
  );
  stdout.writeln(
    'Projected Net Worth: ${RupiahFormatter.format(result.snapshot.projectedNetWorthRp)}',
  );
  for (final summary in result.obligationsReport.owedByMe) {
    stdout.writeln(
      'Obligation "${summary.obligation.name}": '
      'paid ${RupiahFormatter.format(summary.totalSettledRp)} / '
      '${RupiahFormatter.format(summary.totalCreatedRp)} '
      '(remaining ${RupiahFormatter.format(summary.remainingRp)})',
    );
  }
}

class MigrationResult {
  const MigrationResult({
    required this.ledger,
    required this.snapshot,
    required this.obligationsReport,
    required this.expectedRealbyteBalancesRp,
    required this.skippedZeroFeeCount,
  });

  final LedgerData ledger;
  final PointInTimeSnapshot snapshot;
  final OpenObligationsReport obligationsReport;
  final Map<String, int> expectedRealbyteBalancesRp;
  final int skippedZeroFeeCount;
}

class RealbyteMigrationConverter {
  RealbyteMigrationConverter({required this.inputPath});

  final String inputPath;
  final Uuid uuidGenerator = const Uuid();

  String deterministicID(String kind, String sourceUID) {
    return uuidGenerator.v5(
      Namespace.url.value,
      'money-manager:realbyte:$kind:$sourceUID',
    );
  }

  int coreDataToUnixMilliseconds(num? rawCoreDataSeconds, int fallbackMillis) {
    if (rawCoreDataSeconds == null || rawCoreDataSeconds == 0) {
      return fallbackMillis;
    }
    return ((rawCoreDataSeconds.toDouble() + coreDataEpochOffsetSeconds) * 1000)
        .round();
  }

  String? cleanOptionalText(Object? rawValue) {
    if (rawValue == null) {
      return null;
    }
    final trimmed = rawValue.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  MigrationResult convert() {
    final sourceDatabase = sqlite3.open(inputPath, mode: OpenMode.readOnly);
    try {
      final nowMilliseconds = DateTime.now().millisecondsSinceEpoch;
      final categoryMapResult = readActiveCategories(
        sourceDatabase,
        nowMilliseconds,
      );
      final categories = categoryMapResult.categories;
      final categoryIDByRealbyteUID = categoryMapResult.idByRealbyteUID;

      final openingBalancesByRealbyteUID =
          computeOpeningBalances(sourceDatabase);
      final assetMapResult = readActiveAssets(
        sourceDatabase,
        openingBalancesByRealbyteUID,
        nowMilliseconds,
      );
      final assets = assetMapResult.assets;
      final assetIDByRealbyteUID = assetMapResult.idByRealbyteUID;
      final assetByID = {for (final asset in assets) asset.id: asset};

      final expectedRealbyteBalancesRp = computeRealbyteBalances(
        sourceDatabase,
        assetIDByRealbyteUID,
      );

      final rawEventRows = sourceDatabase.select('''
        SELECT ZUID, ZDO_TYPE, ZDATE, ZTXDATESTR, ZASSETUID, ZTOASSETUID,
               ZCATEGORYUID, ZAMOUNT, ZCONTENT, ZMEMO, ZTXUIDTRANS, ZTXUIDFEE
        FROM ZINOUTCOME
        WHERE COALESCE(ZISDEL, 0) = 0
        ORDER BY ZDATE ASC, Z_PK ASC
      ''');

      final rawRowByUID = <String, Row>{
        for (final row in rawEventRows) row['ZUID'].toString(): row,
      };

      // Find investment withdrawal fee rows (e.g. US Stocks Rp 9.500 Admin fee linked to a sale)
      // so we can gross up the investment_sale and record the fee from the receiving account.
      final grossUpFeeRowByTransferOutUID = <String, Row>{};
      final absorbedFeeUIDs = <String>{};
      for (final row in rawEventRows) {
        final doType = row['ZDO_TYPE']?.toString() ?? '';
        if (doType != '3') {
          continue;
        }
        final sourceAssetID = assetIDByRealbyteUID[row['ZASSETUID']?.toString()];
        final sourceAsset =
            sourceAssetID == null ? null : assetByID[sourceAssetID];
        final linkedFeeUID = cleanOptionalText(row['ZTXUIDFEE']);
        if (sourceAsset?.type != AssetType.investment || linkedFeeUID == null) {
          continue;
        }
        final feeRow = rawRowByUID[linkedFeeUID];
        if (feeRow == null) {
          continue;
        }
        final feeAssetID = assetIDByRealbyteUID[feeRow['ZASSETUID']?.toString()];
        final feeAmountRp = ((feeRow['ZAMOUNT'] as num?) ?? 0).round();
        if (feeAssetID == sourceAssetID && feeAmountRp > 0) {
          grossUpFeeRowByTransferOutUID[row['ZUID'].toString()] = feeRow;
          absorbedFeeUIDs.add(linkedFeeUID);
        }
      }

      final obligations = <Obligation>[];
      final events = <FinancialEvent>[];
      final journalEntries = <JournalEntry>[];
      var skippedZeroFeeCount = 0;

      for (final row in rawEventRows) {
        final sourceUID = row['ZUID'].toString();
        final doType = row['ZDO_TYPE']?.toString() ?? '';
        final dateString = row['ZTXDATESTR']?.toString() ?? '';
        final amountRp = ((row['ZAMOUNT'] as num?) ?? 0).round();
        final occurredAt = coreDataToUnixMilliseconds(
          row['ZDATE'] as num?,
          nowMilliseconds,
        );
        final contentTitle = cleanOptionalText(row['ZCONTENT']);
        final memoText = cleanOptionalText(row['ZMEMO']);
        final sourceAssetUID = row['ZASSETUID']?.toString() ?? '';
        final sourceAssetID = assetIDByRealbyteUID[sourceAssetUID];
        if (sourceAssetID == null) {
          throw StateError('Unknown asset UID "$sourceAssetUID" on event $sourceUID');
        }
        final sourceAsset = assetByID[sourceAssetID]!;
        final sourceCategoryUID = cleanOptionalText(row['ZCATEGORYUID']);
        final mappedCategoryID = sourceCategoryUID == null
            ? null
            : categoryIDByRealbyteUID[sourceCategoryUID];

        if (doType == '4') {
          // Handled via paired ZDO_TYPE = '3' transfer out row.
          continue;
        }

        if ((doType == '7' || doType == '8') &&
            dateString == openingSnapshotDate) {
          // Absorbed into Asset.initialBalanceRp.
          continue;
        }

        if (absorbedFeeUIDs.contains(sourceUID)) {
          // Handled together with its linked investment_sale below.
          continue;
        }

        if (amountRp <= 0) {
          skippedZeroFeeCount++;
          continue;
        }

        final eventID = deterministicID('event', sourceUID);

        void attachJournalIfPresent(String? note, String targetEventID) {
          if (note == null) {
            return;
          }
          journalEntries.add(
            JournalEntry(
              id: deterministicID('journal', targetEventID),
              content: note,
              occurredAt: occurredAt,
              eventID: targetEventID,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );
        }

        if (doType == '7' || doType == '8') {
          events.add(
            FinancialEvent(
              id: eventID,
              type: EventType.adjustment,
              amountRp: amountRp,
              occurredAt: occurredAt,
              title: contentTitle ?? 'Balance adjustment',
              toAssetID: doType == '7' ? sourceAssetID : null,
              fromAssetID: doType == '8' ? sourceAssetID : null,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );
          attachJournalIfPresent(memoText, eventID);
          continue;
        }

        if (doType == '3') {
          final partnerUID = cleanOptionalText(row['ZTXUIDTRANS']);
          final partnerRow = partnerUID == null ? null : rawRowByUID[partnerUID];
          final destinationAssetUID = partnerRow != null
              ? partnerRow['ZASSETUID']?.toString() ?? ''
              : row['ZTOASSETUID']?.toString() ?? '';
          final destinationAssetID = assetIDByRealbyteUID[destinationAssetUID];
          if (destinationAssetID == null) {
            throw StateError(
              'Missing destination asset "$destinationAssetUID" for transfer $sourceUID',
            );
          }
          final destinationAsset = assetByID[destinationAssetID]!;

          final EventType transferType;
          if (sourceAsset.type == AssetType.account &&
              destinationAsset.type == AssetType.investment) {
            transferType = EventType.investmentPurchase;
          } else if (sourceAsset.type == AssetType.investment &&
              destinationAsset.type == AssetType.account) {
            transferType = EventType.investmentSale;
          } else {
            transferType = EventType.transfer;
          }

          final grossUpFeeRow = grossUpFeeRowByTransferOutUID[sourceUID];
          final grossUpFeeRp = grossUpFeeRow == null
              ? 0
              : ((grossUpFeeRow['ZAMOUNT'] as num?) ?? 0).round();

          events.add(
            FinancialEvent(
              id: eventID,
              type: transferType,
              amountRp: amountRp + grossUpFeeRp,
              occurredAt: occurredAt,
              title: contentTitle,
              fromAssetID: sourceAssetID,
              toAssetID: destinationAssetID,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );

          final partnerMemo =
              partnerRow == null ? null : cleanOptionalText(partnerRow['ZMEMO']);
          attachJournalIfPresent(memoText ?? partnerMemo, eventID);

          if (grossUpFeeRow != null && grossUpFeeRp > 0) {
            final feeSourceUID = grossUpFeeRow['ZUID'].toString();
            final feeCategoryUID =
                cleanOptionalText(grossUpFeeRow['ZCATEGORYUID']);
            final feeCategoryID = feeCategoryUID == null
                ? null
                : categoryIDByRealbyteUID[feeCategoryUID];
            final feeEventID = deterministicID('event', feeSourceUID);
            events.add(
              FinancialEvent(
                id: feeEventID,
                type: EventType.expense,
                amountRp: grossUpFeeRp,
                occurredAt: occurredAt,
                title: '${sourceAsset.name} withdrawal fee',
                fromAssetID: destinationAssetID,
                categoryID: feeCategoryID,
                createdAt: occurredAt,
                updatedAt: occurredAt,
              ),
            );
            attachJournalIfPresent(
              cleanOptionalText(grossUpFeeRow['ZMEMO']),
              feeEventID,
            );
          }
          continue;
        }

        if (sourceAsset.type == AssetType.investment) {
          events.add(
            FinancialEvent(
              id: eventID,
              type: doType == '0'
                  ? EventType.assetAppreciation
                  : EventType.assetDepreciation,
              amountRp: amountRp,
              occurredAt: occurredAt,
              title: contentTitle,
              toAssetID: doType == '0' ? sourceAssetID : null,
              fromAssetID: doType == '1' ? sourceAssetID : null,
              categoryID: mappedCategoryID,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );
          attachJournalIfPresent(memoText, eventID);
          continue;
        }

        // Special case confirmed by user: 2026-08-31 ShopeePay Refund 'Difference' -> adjustment.
        if (doType == '0' &&
            dateString == '2026-08-31' &&
            sourceAsset.name == 'ShopeePay' &&
            amountRp == 65867 &&
            contentTitle == 'Difference') {
          events.add(
            FinancialEvent(
              id: eventID,
              type: EventType.adjustment,
              amountRp: amountRp,
              occurredAt: occurredAt,
              title: 'Refund difference',
              toAssetID: sourceAssetID,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );
          attachJournalIfPresent(memoText, eventID);
          continue;
        }

        // Special case confirmed by user: iPhone 17 Pro 12x installment obligation + first payment.
        if (doType == '1' &&
            dateString == '2026-11-28' &&
            contentTitle == 'iPhone 17 Pro' &&
            amountRp == 1833333) {
          final obligationID = deterministicID('obligation', 'iphone-17-pro');
          final creationTimestamp = occurredAt - 1000;
          obligations.add(
            Obligation(
              id: obligationID,
              name: 'iPhone 17 Pro',
              direction: ObligationDirection.owedByMe,
              categoryID: mappedCategoryID,
              initialAmountRp: 0,
              isClosed: false,
              createdAt: creationTimestamp,
              updatedAt: creationTimestamp,
            ),
          );
          events.add(
            FinancialEvent(
              id: deterministicID('event', 'iphone-17-pro-debt-creation'),
              type: EventType.debtCreation,
              amountRp: iphoneInstallmentTotalRp,
              occurredAt: creationTimestamp,
              title: 'iPhone 17 Pro (12x installment)',
              obligationID: obligationID,
              categoryID: mappedCategoryID,
              createdAt: creationTimestamp,
              updatedAt: creationTimestamp,
            ),
          );
          events.add(
            FinancialEvent(
              id: eventID,
              type: EventType.debtPayment,
              amountRp: amountRp,
              occurredAt: occurredAt,
              title: contentTitle,
              fromAssetID: sourceAssetID,
              obligationID: obligationID,
              categoryID: mappedCategoryID,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );
          attachJournalIfPresent(memoText, eventID);
          continue;
        }

        if (doType == '0' || doType == '1') {
          events.add(
            FinancialEvent(
              id: eventID,
              type: doType == '0' ? EventType.income : EventType.expense,
              amountRp: amountRp,
              occurredAt: occurredAt,
              title: contentTitle,
              toAssetID: doType == '0' ? sourceAssetID : null,
              fromAssetID: doType == '1' ? sourceAssetID : null,
              categoryID: mappedCategoryID,
              createdAt: occurredAt,
              updatedAt: occurredAt,
            ),
          );
          attachJournalIfPresent(memoText, eventID);
          continue;
        }

        throw StateError('Unsupported Realbyte ZDO_TYPE "$doType" on $sourceUID');
      }

      final ledger = LedgerData(
        categories: categories,
        assets: assets,
        obligations: obligations,
        events: events,
        journalEntries: journalEntries,
      );

      for (final event in ledger.events) {
        final validation = EventValidator.validate(event, ledger);
        if (validation case Err(:final message)) {
          throw StateError(
            'Event validation failed for ${event.id} (${event.type.databaseValue}, '
            'title=${event.title}, amount=${event.amountRp}): $message',
          );
        }
      }

      final snapshot = SnapshotProjector.project(ledger);
      for (final asset in ledger.assets) {
        final projectedRp = snapshot.assetBalancesRp[asset.id] ?? 0;
        final expectedRp = expectedRealbyteBalancesRp[asset.id] ?? 0;
        if (projectedRp != expectedRp) {
          throw StateError(
            'Balance mismatch on "${asset.name}": '
            'projected=$projectedRp != expected=$expectedRp',
          );
        }
      }

      final obligationsReport = OpenObligationsReportBuilder.build(ledger);

      return MigrationResult(
        ledger: ledger,
        snapshot: snapshot,
        obligationsReport: obligationsReport,
        expectedRealbyteBalancesRp: expectedRealbyteBalancesRp,
        skippedZeroFeeCount: skippedZeroFeeCount,
      );
    } finally {
      sourceDatabase.close();
    }
  }

  ({List<Category> categories, Map<String, String> idByRealbyteUID})
      readActiveCategories(Database sourceDatabase, int fallbackMillis) {
    final rows = sourceDatabase.select('''
      SELECT ZUID, ZNAME, ZPUID, ZORDER, ZUTIME
      FROM ZCATEGORY
      WHERE COALESCE(ZISDEL, 0) = 0
      ORDER BY ZORDER ASC, Z_PK ASC
    ''');

    final activeRowByUID = <String, Row>{
      for (final row in rows) row['ZUID'].toString(): row,
    };
    final idByRealbyteUID = <String, String>{
      for (final uid in activeRowByUID.keys)
        uid: deterministicID('category', uid),
    };

    // Emit parents before children so foreign key inserts always succeed.
    final emittedUIDs = <String>{};
    final orderedCategories = <Category>[];

    void emitCategory(String sourceUID, Set<String> visiting) {
      if (emittedUIDs.contains(sourceUID)) {
        return;
      }
      final row = activeRowByUID[sourceUID];
      if (row == null) {
        return;
      }
      visiting.add(sourceUID);
      final rawParentUID = cleanOptionalText(row['ZPUID']);
      String? resolvedParentID;
      if (rawParentUID != null &&
          rawParentUID != '0' &&
          rawParentUID != sourceUID &&
          activeRowByUID.containsKey(rawParentUID) &&
          !visiting.contains(rawParentUID)) {
        emitCategory(rawParentUID, visiting);
        resolvedParentID = idByRealbyteUID[rawParentUID];
      }
      visiting.remove(sourceUID);

      final timestamp =
          ((row['ZUTIME'] as num?)?.toInt() ?? 0) > 0
              ? (row['ZUTIME'] as num).toInt()
              : fallbackMillis;
      orderedCategories.add(
        Category(
          id: idByRealbyteUID[sourceUID]!,
          name: cleanOptionalText(row['ZNAME']) ?? 'Unnamed Category',
          parentID: resolvedParentID,
          sortOrder: (row['ZORDER'] as num?)?.toInt() ?? 0,
          isArchived: false,
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      emittedUIDs.add(sourceUID);
    }

    for (final uid in activeRowByUID.keys) {
      emitCategory(uid, <String>{});
    }

    return (
      categories: orderedCategories,
      idByRealbyteUID: idByRealbyteUID,
    );
  }

  Map<String, int> computeOpeningBalances(Database sourceDatabase) {
    final openingRows = sourceDatabase.select(
      '''
      SELECT ZDO_TYPE, ZASSETUID, ZAMOUNT
      FROM ZINOUTCOME
      WHERE COALESCE(ZISDEL, 0) = 0
        AND ZDO_TYPE IN ('7', '8')
        AND ZTXDATESTR = ?
      ''',
      [openingSnapshotDate],
    );

    final openingByAssetUID = <String, int>{};
    for (final row in openingRows) {
      final assetUID = row['ZASSETUID']?.toString() ?? '';
      final amountRp = ((row['ZAMOUNT'] as num?) ?? 0).round();
      final signedDelta = row['ZDO_TYPE']?.toString() == '7'
          ? amountRp
          : -amountRp;
      openingByAssetUID[assetUID] =
          (openingByAssetUID[assetUID] ?? 0) + signedDelta;
    }
    return openingByAssetUID;
  }

  ({List<Asset> assets, Map<String, String> idByRealbyteUID}) readActiveAssets(
    Database sourceDatabase,
    Map<String, int> openingBalancesByRealbyteUID,
    int fallbackMillis,
  ) {
    final rows = sourceDatabase.select('''
      SELECT ZUID, ZNICNAME, ZGROUPUID, ZORDER, ZUTIME
      FROM ZASSET
      WHERE COALESCE(ZISDEL, 0) = 0
      ORDER BY ZORDER ASC, Z_PK ASC
    ''');

    final assets = <Asset>[];
    final idByRealbyteUID = <String, String>{};
    for (final row in rows) {
      final sourceUID = row['ZUID'].toString();
      final assetID = deterministicID('asset', sourceUID);
      idByRealbyteUID[sourceUID] = assetID;
      final groupUID = row['ZGROUPUID']?.toString() ?? '';
      final assetType =
          groupUID == '8' ? AssetType.investment : AssetType.account;
      final timestamp =
          ((row['ZUTIME'] as num?)?.toInt() ?? 0) > 0
              ? (row['ZUTIME'] as num).toInt()
              : fallbackMillis;

      assets.add(
        Asset(
          id: assetID,
          name: cleanOptionalText(row['ZNICNAME']) ?? 'Unnamed Asset',
          type: assetType,
          initialBalanceRp: openingBalancesByRealbyteUID[sourceUID] ?? 0,
          sortOrder: (row['ZORDER'] as num?)?.toInt() ?? 0,
          isArchived: false,
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    }

    return (assets: assets, idByRealbyteUID: idByRealbyteUID);
  }

  Map<String, int> computeRealbyteBalances(
    Database sourceDatabase,
    Map<String, String> assetIDByRealbyteUID,
  ) {
    final balances = <String, int>{
      for (final assetID in assetIDByRealbyteUID.values) assetID: 0,
    };
    final rows = sourceDatabase.select('''
      SELECT ZDO_TYPE, ZASSETUID, ZAMOUNT
      FROM ZINOUTCOME
      WHERE COALESCE(ZISDEL, 0) = 0
    ''');

    for (final row in rows) {
      final assetID = assetIDByRealbyteUID[row['ZASSETUID']?.toString()];
      if (assetID == null) {
        continue;
      }
      final doType = row['ZDO_TYPE']?.toString() ?? '';
      final amountRp = ((row['ZAMOUNT'] as num?) ?? 0).round();
      if (doType == '0' || doType == '4' || doType == '7') {
        balances[assetID] = (balances[assetID] ?? 0) + amountRp;
      } else if (doType == '1' || doType == '3' || doType == '8') {
        balances[assetID] = (balances[assetID] ?? 0) - amountRp;
      }
    }
    return balances;
  }
}

void writeDriftDatabaseSnapshot(File outputFile, LedgerData ledger) {
  if (outputFile.existsSync()) {
    outputFile.deleteSync();
  }
  final workingFile = File('${outputFile.path}.tmp');
  if (workingFile.existsSync()) {
    workingFile.deleteSync();
  }

  final targetDatabase = sqlite3.open(workingFile.path);
  try {
    targetDatabase.execute('PRAGMA foreign_keys = ON;');
    targetDatabase.execute('PRAGMA user_version = 1;');

    createDriftSchema(targetDatabase);

    targetDatabase.execute('BEGIN TRANSACTION;');
    try {
      final insertCategory = targetDatabase.prepare('''
        INSERT INTO categories (
          id, name, parent_id, icon, color, sort_order, is_archived,
          created_at, updated_at, deleted_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''');
      for (final category in ledger.categories) {
        insertCategory.execute([
          category.id,
          category.name,
          category.parentID,
          category.icon,
          category.color,
          category.sortOrder,
          category.isArchived ? 1 : 0,
          category.createdAt,
          category.updatedAt,
          category.deletedAt,
        ]);
      }
      insertCategory.close();

      final insertAsset = targetDatabase.prepare('''
        INSERT INTO assets (
          id, name, type, category_id, initial_balance_rp, sort_order,
          is_archived, created_at, updated_at, deleted_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''');
      for (final asset in ledger.assets) {
        insertAsset.execute([
          asset.id,
          asset.name,
          asset.type.databaseValue,
          asset.categoryID,
          asset.initialBalanceRp,
          asset.sortOrder,
          asset.isArchived ? 1 : 0,
          asset.createdAt,
          asset.updatedAt,
          asset.deletedAt,
        ]);
      }
      insertAsset.close();

      final insertObligation = targetDatabase.prepare('''
        INSERT INTO obligations (
          id, name, direction, counterparty, category_id, initial_amount_rp,
          is_closed, created_at, updated_at, deleted_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''');
      for (final obligation in ledger.obligations) {
        insertObligation.execute([
          obligation.id,
          obligation.name,
          obligation.direction.databaseValue,
          obligation.counterparty,
          obligation.categoryID,
          obligation.initialAmountRp,
          obligation.isClosed ? 1 : 0,
          obligation.createdAt,
          obligation.updatedAt,
          obligation.deletedAt,
        ]);
      }
      insertObligation.close();

      final insertEvent = targetDatabase.prepare('''
        INSERT INTO events (
          id, type, amount_rp, occurred_at, title, from_asset_id, to_asset_id,
          obligation_id, category_id, related_event_id, created_at, updated_at,
          deleted_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''');
      for (final event in ledger.events) {
        insertEvent.execute([
          event.id,
          event.type.databaseValue,
          event.amountRp,
          event.occurredAt,
          event.title,
          event.fromAssetID,
          event.toAssetID,
          event.obligationID,
          event.categoryID,
          event.relatedEventID,
          event.createdAt,
          event.updatedAt,
          event.deletedAt,
        ]);
      }
      insertEvent.close();

      final insertJournal = targetDatabase.prepare('''
        INSERT INTO journal_entries (
          id, content, occurred_at, event_id, asset_id, obligation_id,
          created_at, updated_at, deleted_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''');
      for (final entry in ledger.journalEntries) {
        insertJournal.execute([
          entry.id,
          entry.content,
          entry.occurredAt,
          entry.eventID,
          entry.assetID,
          entry.obligationID,
          entry.createdAt,
          entry.updatedAt,
          entry.deletedAt,
        ]);
      }
      insertJournal.close();

      targetDatabase.execute('COMMIT;');
    } catch (error) {
      targetDatabase.execute('ROLLBACK;');
      rethrow;
    }

    targetDatabase.execute('VACUUM INTO ?', [outputFile.path]);
  } finally {
    targetDatabase.close();
    if (workingFile.existsSync()) {
      workingFile.deleteSync();
    }
  }
}

void createDriftSchema(Database targetDatabase) {
  targetDatabase.execute('''
    CREATE TABLE categories (
      id TEXT NOT NULL PRIMARY KEY,
      name TEXT NOT NULL,
      parent_id TEXT NULL REFERENCES categories (id),
      icon TEXT NULL,
      color INTEGER NULL,
      sort_order INTEGER NOT NULL DEFAULT 0,
      is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER NULL
    );
  ''');
  targetDatabase.execute(
    'CREATE INDEX idx_categories_parent_id ON categories (parent_id);',
  );

  targetDatabase.execute('''
    CREATE TABLE assets (
      id TEXT NOT NULL PRIMARY KEY,
      name TEXT NOT NULL,
      type TEXT NOT NULL,
      category_id TEXT NULL REFERENCES categories (id),
      initial_balance_rp INTEGER NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0,
      is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER NULL
    );
  ''');

  targetDatabase.execute('''
    CREATE TABLE obligations (
      id TEXT NOT NULL PRIMARY KEY,
      name TEXT NOT NULL,
      direction TEXT NOT NULL,
      counterparty TEXT NULL,
      category_id TEXT NULL REFERENCES categories (id),
      initial_amount_rp INTEGER NOT NULL DEFAULT 0,
      is_closed INTEGER NOT NULL DEFAULT 0 CHECK (is_closed IN (0, 1)),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER NULL
    );
  ''');

  targetDatabase.execute('''
    CREATE TABLE events (
      id TEXT NOT NULL PRIMARY KEY,
      type TEXT NOT NULL,
      amount_rp INTEGER NOT NULL,
      occurred_at INTEGER NOT NULL,
      title TEXT NULL,
      from_asset_id TEXT NULL REFERENCES assets (id),
      to_asset_id TEXT NULL REFERENCES assets (id),
      obligation_id TEXT NULL REFERENCES obligations (id),
      category_id TEXT NULL REFERENCES categories (id),
      related_event_id TEXT NULL REFERENCES events (id),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER NULL,
      CHECK (amount_rp > 0)
    );
  ''');
  targetDatabase.execute(
    'CREATE INDEX idx_events_occurred_at ON events (occurred_at);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_events_type ON events (type);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_events_category_id ON events (category_id);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_events_from_asset_id ON events (from_asset_id);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_events_to_asset_id ON events (to_asset_id);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_events_obligation_id ON events (obligation_id);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_events_related_event_id ON events (related_event_id);',
  );

  targetDatabase.execute('''
    CREATE TABLE journal_entries (
      id TEXT NOT NULL PRIMARY KEY,
      content TEXT NOT NULL,
      occurred_at INTEGER NOT NULL,
      event_id TEXT NULL REFERENCES events (id),
      asset_id TEXT NULL REFERENCES assets (id),
      obligation_id TEXT NULL REFERENCES obligations (id),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER NULL
    );
  ''');
  targetDatabase.execute(
    'CREATE INDEX idx_journal_entries_event_id ON journal_entries (event_id);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_journal_entries_asset_id ON journal_entries (asset_id);',
  );
  targetDatabase.execute(
    'CREATE INDEX idx_journal_entries_obligation_id ON journal_entries (obligation_id);',
  );

  targetDatabase.execute('''
    CREATE TABLE local_sync_meta (
      key TEXT NOT NULL PRIMARY KEY,
      value TEXT NOT NULL
    );
  ''');
}
