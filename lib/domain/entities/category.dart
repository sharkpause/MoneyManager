class Category {
  const Category({
    required this.id,
    required this.name,
    this.parentID,
    this.icon,
    this.color,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String? parentID;
  final String? icon;
  final int? color;
  final int sortOrder;
  final bool isArchived;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;

  static List<Category> sortList(Iterable<Category> source) {
    final sorted = source.toList();
    sorted.sort((firstCategory, secondCategory) {
      final byOrder =
          firstCategory.sortOrder.compareTo(secondCategory.sortOrder);
      return byOrder != 0
          ? byOrder
          : firstCategory.name
              .toLowerCase()
              .compareTo(secondCategory.name.toLowerCase());
    });
    return sorted;
  }

  static Map<String?, List<Category>> groupByParent(
    Iterable<Category> source,
    Map<String, Category> lookupByID,
  ) {
    final childrenByParent = <String?, List<Category>>{};
    for (final category in source) {
      final parentID = category.parentID;
      final resolvedParentID =
          parentID != null && lookupByID.containsKey(parentID)
              ? parentID
              : null;
      childrenByParent.putIfAbsent(resolvedParentID, () => []).add(category);
    }
    return childrenByParent;
  }

  Category copyWith({
    String? id,
    String? name,
    String? Function()? parentID,
    String? Function()? icon,
    int? Function()? color,
    int? sortOrder,
    bool? isArchived,
    int? createdAt,
    int? updatedAt,
    int? Function()? deletedAt,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      parentID: parentID != null ? parentID() : this.parentID,
      icon: icon != null ? icon() : this.icon,
      color: color != null ? color() : this.color,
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
        other is Category &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            name == other.name &&
            parentID == other.parentID &&
            icon == other.icon &&
            color == other.color &&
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
        parentID,
        icon,
        color,
        sortOrder,
        isArchived,
        createdAt,
        updatedAt,
        deletedAt,
      );
}
