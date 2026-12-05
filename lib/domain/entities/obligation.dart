enum ObligationDirection {
  owedByMe('owed_by_me'),
  owedToMe('owed_to_me');

  const ObligationDirection(this.databaseValue);

  final String databaseValue;

  static ObligationDirection fromDatabaseValue(String value) {
    for (final item in values) {
      if (item.databaseValue == value) return item;
    }
    throw ArgumentError.value(value, 'value', 'Unknown ObligationDirection');
  }
}

class Obligation {
  const Obligation({
    required this.id,
    required this.name,
    required this.direction,
    this.counterparty,
    this.categoryID,
    this.initialAmountRp = 0,
    this.isClosed = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final ObligationDirection direction;
  final String? counterparty;
  final String? categoryID;
  final int initialAmountRp;
  final bool isClosed;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Obligation copyWith({
    String? id,
    String? name,
    ObligationDirection? direction,
    String? Function()? counterparty,
    String? Function()? categoryID,
    int? initialAmountRp,
    bool? isClosed,
    int? createdAt,
    int? updatedAt,
    int? Function()? deletedAt,
  }) {
    return Obligation(
      id: id ?? this.id,
      name: name ?? this.name,
      direction: direction ?? this.direction,
      counterparty: counterparty != null ? counterparty() : this.counterparty,
      categoryID: categoryID != null ? categoryID() : this.categoryID,
      initialAmountRp: initialAmountRp ?? this.initialAmountRp,
      isClosed: isClosed ?? this.isClosed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Obligation &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            name == other.name &&
            direction == other.direction &&
            counterparty == other.counterparty &&
            categoryID == other.categoryID &&
            initialAmountRp == other.initialAmountRp &&
            isClosed == other.isClosed &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt &&
            deletedAt == other.deletedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        direction,
        counterparty,
        categoryID,
        initialAmountRp,
        isClosed,
        createdAt,
        updatedAt,
        deletedAt,
      );
}
