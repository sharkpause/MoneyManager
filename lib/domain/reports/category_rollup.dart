import '../entities/category.dart';
import 'period_resolver.dart';

class CategorySlice {
  const CategorySlice({
    required this.categoryID,
    required this.name,
    required this.amountRp,
    required this.sharePercent,
    required this.isGeneric,
    required this.hasChildren,
    required this.eventIDs,
  });

  final String? categoryID;
  final String name;
  final int amountRp;
  final double sharePercent;
  final bool isGeneric;
  final bool hasChildren;
  final List<String> eventIDs;
}

abstract final class CategoryRollupEngine {
  static List<CategorySlice> rollup({
    required List<FlowItem> items,
    required Map<String, Category> categoriesByID,
    String? drillCategoryID,
  }) {
    if (drillCategoryID != null &&
        !categoriesByID.containsKey(drillCategoryID)) {
      return const [];
    }

    final childCategoryFlags = <String, bool>{};
    for (final category in categoriesByID.values) {
      if (category.parentID != null) {
        childCategoryFlags[category.parentID!] = true;
      }
    }

    final buckets = <String, SliceAccumulator>{};
    var totalRp = 0;

    for (final item in items) {
      if (item.amountRp <= 0) continue;

      final resolvedTarget = resolveTargetBucket(
        item: item,
        categoriesByID: categoriesByID,
        hasChildrenMap: childCategoryFlags,
        drillCategoryID: drillCategoryID,
      );
      if (resolvedTarget == null) continue;

      totalRp += item.amountRp;
      final accumulator = buckets.putIfAbsent(
        resolvedTarget.key,
        () => SliceAccumulator(
          categoryID: resolvedTarget.categoryID,
          name: resolvedTarget.name,
          isGeneric: resolvedTarget.isGeneric,
          hasChildren: resolvedTarget.hasChildren,
        ),
      );
      accumulator.amountRp += item.amountRp;
      accumulator.eventIDs.add(item.eventID);
    }

    if (buckets.isEmpty) return const [];

    final sortedAccumulators = buckets.values.toList()
      ..sort((firstSlice, secondSlice) {
        final byAmount = secondSlice.amountRp.compareTo(firstSlice.amountRp);
        return byAmount != 0
            ? byAmount
            : firstSlice.name.compareTo(secondSlice.name);
      });

    return sortedAccumulators
        .map(
          (accumulator) => CategorySlice(
            categoryID: accumulator.categoryID,
            name: accumulator.name,
            amountRp: accumulator.amountRp,
            sharePercent:
                totalRp > 0 ? (accumulator.amountRp * 100.0) / totalRp : 0.0,
            isGeneric: accumulator.isGeneric,
            hasChildren: accumulator.hasChildren,
            eventIDs: List.unmodifiable(accumulator.eventIDs),
          ),
        )
        .toList(growable: false);
  }

  static BucketTarget? resolveTargetBucket({
    required FlowItem item,
    required Map<String, Category> categoriesByID,
    required Map<String, bool> hasChildrenMap,
    required String? drillCategoryID,
  }) {
    final categoryID = item.categoryID;

    if (drillCategoryID == null) {
      if (categoryID == null) {
        final fallbackName = item.fallbackGroupName ?? 'Other';
        return BucketTarget(
          key: 'fallback:$fallbackName',
          categoryID: null,
          name: fallbackName,
          isGeneric: false,
          hasChildren: false,
        );
      }

      final rootCategory = findRootAncestor(categoryID, categoriesByID);
      if (rootCategory == null) {
        final fallbackName = item.fallbackGroupName ?? 'Uncategorized';
        return BucketTarget(
          key: 'fallback:$fallbackName',
          categoryID: null,
          name: fallbackName,
          isGeneric: false,
          hasChildren: false,
        );
      }
      return BucketTarget(
        key: 'cat:${rootCategory.id}',
        categoryID: rootCategory.id,
        name: rootCategory.name,
        isGeneric: false,
        hasChildren: hasChildrenMap[rootCategory.id] ?? false,
      );
    }

    if (categoryID == null) return null;

    if (categoryID == drillCategoryID) {
      final parentCategory = categoriesByID[drillCategoryID]!;
      final parentHasChildren = hasChildrenMap[drillCategoryID] ?? false;
      return BucketTarget(
        key: parentHasChildren
            ? 'generic:$drillCategoryID'
            : 'cat:$drillCategoryID',
        categoryID: drillCategoryID,
        name: parentHasChildren ? 'Generic' : parentCategory.name,
        isGeneric: parentHasChildren,
        hasChildren: false,
      );
    }

    final directChild = findDirectChildUnder(
      categoryID: categoryID,
      ancestorID: drillCategoryID,
      categoriesByID: categoriesByID,
    );
    if (directChild == null) return null;

    return BucketTarget(
      key: 'cat:${directChild.id}',
      categoryID: directChild.id,
      name: directChild.name,
      isGeneric: false,
      hasChildren: hasChildrenMap[directChild.id] ?? false,
    );
  }

  static Category? findRootAncestor(
    String categoryID,
    Map<String, Category> categoriesByID,
  ) {
    final visitedIDs = <String>{};
    var currentCategory = categoriesByID[categoryID];
    while (currentCategory != null) {
      if (!visitedIDs.add(currentCategory.id)) return currentCategory;
      final parentID = currentCategory.parentID;
      if (parentID == null) return currentCategory;
      final parentCategory = categoriesByID[parentID];
      if (parentCategory == null) return currentCategory;
      currentCategory = parentCategory;
    }
    return null;
  }

  static Category? findDirectChildUnder({
    required String categoryID,
    required String ancestorID,
    required Map<String, Category> categoriesByID,
  }) {
    final visitedIDs = <String>{};
    var currentCategory = categoriesByID[categoryID];
    while (currentCategory != null) {
      if (!visitedIDs.add(currentCategory.id)) return null;
      if (currentCategory.parentID == ancestorID) return currentCategory;
      final parentID = currentCategory.parentID;
      if (parentID == null) return null;
      currentCategory = categoriesByID[parentID];
    }
    return null;
  }
}

class BucketTarget {
  const BucketTarget({
    required this.key,
    required this.categoryID,
    required this.name,
    required this.isGeneric,
    required this.hasChildren,
  });

  final String key;
  final String? categoryID;
  final String name;
  final bool isGeneric;
  final bool hasChildren;
}

class SliceAccumulator {
  SliceAccumulator({
    required this.categoryID,
    required this.name,
    required this.isGeneric,
    required this.hasChildren,
  });

  final String? categoryID;
  final String name;
  final bool isGeneric;
  final bool hasChildren;
  int amountRp = 0;
  final List<String> eventIDs = [];
}
