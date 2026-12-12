import 'package:drift/drift.dart';

@DataClassName('CategoryRow')
@TableIndex(name: 'idx_categories_parent_id', columns: {#parentID})
class Categories extends Table {
  @override
  String get tableName => 'categories';

  @override
  Set<Column> get primaryKey => {id};

  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get parentID =>
      text().named('parent_id').nullable().references(Categories, #id)();

  TextColumn get icon => text().nullable()();

  IntColumn get color => integer().nullable()();

  IntColumn get sortOrder =>
      integer().named('sort_order').withDefault(const Constant(0))();

  BoolColumn get isArchived =>
      boolean().named('is_archived').withDefault(const Constant(false))();

  IntColumn get createdAt => integer().named('created_at')();

  IntColumn get updatedAt => integer().named('updated_at')();

  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
}

@DataClassName('AssetRow')
class Assets extends Table {
  @override
  String get tableName => 'assets';

  @override
  Set<Column> get primaryKey => {id};

  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get type => text()();

  TextColumn get categoryID =>
      text().named('category_id').nullable().references(Categories, #id)();

  IntColumn get initialBalanceRp =>
      integer().named('initial_balance_rp').withDefault(const Constant(0))();

  IntColumn get sortOrder =>
      integer().named('sort_order').withDefault(const Constant(0))();

  BoolColumn get isArchived =>
      boolean().named('is_archived').withDefault(const Constant(false))();

  IntColumn get createdAt => integer().named('created_at')();

  IntColumn get updatedAt => integer().named('updated_at')();

  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
}

@DataClassName('ObligationRow')
class Obligations extends Table {
  @override
  String get tableName => 'obligations';

  @override
  Set<Column> get primaryKey => {id};

  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get direction => text()();

  TextColumn get counterparty => text().nullable()();

  TextColumn get categoryID =>
      text().named('category_id').nullable().references(Categories, #id)();

  IntColumn get initialAmountRp =>
      integer().named('initial_amount_rp').withDefault(const Constant(0))();

  BoolColumn get isClosed =>
      boolean().named('is_closed').withDefault(const Constant(false))();

  IntColumn get createdAt => integer().named('created_at')();

  IntColumn get updatedAt => integer().named('updated_at')();

  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
}

@DataClassName('EventRow')
@TableIndex(name: 'idx_events_occurred_at', columns: {#occurredAt})
@TableIndex(name: 'idx_events_type', columns: {#type})
@TableIndex(name: 'idx_events_category_id', columns: {#categoryID})
@TableIndex(name: 'idx_events_from_asset_id', columns: {#fromAssetID})
@TableIndex(name: 'idx_events_to_asset_id', columns: {#toAssetID})
@TableIndex(name: 'idx_events_obligation_id', columns: {#obligationID})
@TableIndex(name: 'idx_events_related_event_id', columns: {#relatedEventID})
class Events extends Table {
  @override
  String get tableName => 'events';

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (amount_rp > 0)'];

  TextColumn get id => text()();

  TextColumn get type => text()();

  IntColumn get amountRp => integer().named('amount_rp')();

  IntColumn get occurredAt => integer().named('occurred_at')();

  TextColumn get title => text().nullable()();

  @ReferenceName('outgoingEvents')
  TextColumn get fromAssetID =>
      text().named('from_asset_id').nullable().references(Assets, #id)();

  @ReferenceName('incomingEvents')
  TextColumn get toAssetID =>
      text().named('to_asset_id').nullable().references(Assets, #id)();

  TextColumn get obligationID =>
      text().named('obligation_id').nullable().references(Obligations, #id)();

  TextColumn get categoryID =>
      text().named('category_id').nullable().references(Categories, #id)();

  TextColumn get relatedEventID =>
      text().named('related_event_id').nullable().references(Events, #id)();

  IntColumn get createdAt => integer().named('created_at')();

  IntColumn get updatedAt => integer().named('updated_at')();

  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
}

@DataClassName('JournalEntryRow')
@TableIndex(name: 'idx_journal_entries_event_id', columns: {#eventID})
@TableIndex(name: 'idx_journal_entries_asset_id', columns: {#assetID})
@TableIndex(name: 'idx_journal_entries_obligation_id', columns: {#obligationID})
class JournalEntries extends Table {
  @override
  String get tableName => 'journal_entries';

  @override
  Set<Column> get primaryKey => {id};

  TextColumn get id => text()();

  TextColumn get content => text()();

  IntColumn get occurredAt => integer().named('occurred_at')();

  TextColumn get eventID =>
      text().named('event_id').nullable().references(Events, #id)();

  TextColumn get assetID =>
      text().named('asset_id').nullable().references(Assets, #id)();

  TextColumn get obligationID =>
      text().named('obligation_id').nullable().references(Obligations, #id)();

  IntColumn get createdAt => integer().named('created_at')();

  IntColumn get updatedAt => integer().named('updated_at')();

  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
}

@DataClassName('BudgetRow')
@TableIndex(name: 'idx_budgets_category_id', columns: {#categoryID})
class Budgets extends Table {
  @override
  String get tableName => 'budgets';

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (monthly_limit_rp > 0)'];

  TextColumn get id => text()();

  TextColumn get name => text()();

  TextColumn get categoryID =>
      text().named('category_id').nullable().references(Categories, #id)();

  IntColumn get monthlyLimitRp => integer().named('monthly_limit_rp')();

  IntColumn get sortOrder =>
      integer().named('sort_order').withDefault(const Constant(0))();

  IntColumn get createdAt => integer().named('created_at')();

  IntColumn get updatedAt => integer().named('updated_at')();

  IntColumn get deletedAt => integer().named('deleted_at').nullable()();
}

@DataClassName('LocalSyncMetaRow')
class LocalSyncMeta extends Table {
  @override
  String get tableName => 'local_sync_meta';

  @override
  Set<Column> get primaryKey => {key};

  TextColumn get key => text()();

  TextColumn get value => text()();
}
