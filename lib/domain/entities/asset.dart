enum AssetType {
  account('account'),
  investment('investment');

  const AssetType(this.databaseValue);

  final String databaseValue;

  static AssetType fromDatabaseValue(String value) {
    for (final item in values) {
      if (item.databaseValue == value) return item;
    }
    throw ArgumentError.value(value, 'value', 'Unknown AssetType');
  }
}

class Asset {
  const Asset({
    required this.id,
    required this.name,
    required this.type,
    this.categoryID,
    this.initialBalanceRp = 0,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final AssetType type;
  final String? categoryID;
  final int initialBalanceRp;
  final int sortOrder;
  final bool isArchived;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Asset copyWith({
    String? id,
    String? name,
    AssetType? type,
    String? Function()? categoryID,
    int? initialBalanceRp,
    int? sortOrder,
    bool? isArchived,
    int? createdAt,
    int? updatedAt,
    int? Function()? deletedAt,
  }) {
    return Asset(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      categoryID: categoryID != null ? categoryID() : this.categoryID,
      initialBalanceRp: initialBalanceRp ?? this.initialBalanceRp,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Asset &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            name == other.name &&
            type == other.type &&
            categoryID == other.categoryID &&
            initialBalanceRp == other.initialBalanceRp &&
            sortOrder == other.sortOrder &&
            isArchived == other.isArchived &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt &&
            deletedAt == other.deletedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        type,
        categoryID,
        initialBalanceRp,
        sortOrder,
        isArchived,
        createdAt,
        updatedAt,
        deletedAt,
      );
}
