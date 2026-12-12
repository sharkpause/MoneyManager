class Budget {
  const Budget({
    required this.id,
    required this.name,
    this.categoryID,
    required this.monthlyLimitRp,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String? categoryID;
  final int monthlyLimitRp;
  final int sortOrder;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  Budget copyWith({
    String? id,
    String? name,
    String? Function()? categoryID,
    int? monthlyLimitRp,
    int? sortOrder,
    int? createdAt,
    int? updatedAt,
    int? Function()? deletedAt,
  }) {
    return Budget(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryID: categoryID != null ? categoryID() : this.categoryID,
      monthlyLimitRp: monthlyLimitRp ?? this.monthlyLimitRp,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt != null ? deletedAt() : this.deletedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Budget &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            name == other.name &&
            categoryID == other.categoryID &&
            monthlyLimitRp == other.monthlyLimitRp &&
            sortOrder == other.sortOrder &&
            createdAt == other.createdAt &&
            updatedAt == other.updatedAt &&
            deletedAt == other.deletedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        categoryID,
        monthlyLimitRp,
        sortOrder,
        createdAt,
        updatedAt,
        deletedAt,
      );
}
