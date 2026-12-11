import 'package:flutter/material.dart';

import '../../../domain/entities/category.dart';
import '../theme/app_theme.dart';
import 'motion_widgets.dart';

class HierarchicalCategorySelector extends StatelessWidget {
  const HierarchicalCategorySelector({
    super.key,
    required this.categories,
    required this.selectedCategoryID,
    required this.onChanged,
    required this.labelText,
    this.allowNull = true,
    this.nullLabel = 'None',
    this.excludedCategoryID,
  });

  final List<Category> categories;
  final String? selectedCategoryID;
  final ValueChanged<String?> onChanged;
  final String labelText;
  final bool allowNull;
  final String nullLabel;
  final String? excludedCategoryID;

  Set<String> collectExcludedIDs(Map<String?, List<Category>> childrenByParent) {
    final rootExcludedID = excludedCategoryID;
    if (rootExcludedID == null) {
      return const {};
    }
    final excludedIDs = <String>{rootExcludedID};
    final queue = <String>[rootExcludedID];
    while (queue.isNotEmpty) {
      final currentID = queue.removeLast();
      final children = childrenByParent[currentID];
      if (children == null) {
        continue;
      }
      for (final child in children) {
        if (excludedIDs.add(child.id)) {
          queue.add(child.id);
        }
      }
    }
    return excludedIDs;
  }

  List<Category> buildSelectedAncestry(
    String? targetCategoryID,
    Map<String, Category> eligibleByID,
  ) {
    if (targetCategoryID == null || !eligibleByID.containsKey(targetCategoryID)) {
      return const [];
    }
    final chain = <Category>[];
    final visitedIDs = <String>{};
    var cursor = eligibleByID[targetCategoryID];
    while (cursor != null && visitedIDs.add(cursor.id)) {
      chain.add(cursor);
      final parentID = cursor.parentID;
      cursor = parentID == null ? null : eligibleByID[parentID];
    }
    return chain.reversed.toList(growable: false);
  }

  void handleLevelSelectionChanged(
    String? selectedValue,
    Category? parentCategory,
  ) {
    if (selectedValue == null) {
      onChanged(parentCategory?.id);
      return;
    }
    onChanged(selectedValue);
  }

  Widget buildLevelDropdown({
    required BuildContext context,
    required int depth,
    required List<Category> options,
    required String? selectedValue,
    required Category? parentCategory,
  }) {
    final isRootLevel = depth == 0;
    final levelAllowNull = isRootLevel ? allowNull : true;
    final levelNullLabel =
        isRootLevel ? nullLabel : 'Keep "${parentCategory!.name}"';
    final levelLabel =
        isRootLevel ? labelText : '${parentCategory!.name} subcategory';
    final indent = (depth * 12.0).clamp(0.0, 36.0);

    final safeSelectedValue =
        options.any((category) => category.id == selectedValue)
            ? selectedValue
            : null;

    return Padding(
      padding: EdgeInsets.only(top: isRootLevel ? 0 : 10, left: indent),
      child: DropdownButtonFormField<String?>(
        key: ValueKey(
          'category-level-$depth-${parentCategory?.id ?? 'root'}-$safeSelectedValue',
        ),
        initialValue: safeSelectedValue,
        isExpanded: true,
        menuMaxHeight: AppTheme.dropdownMenuMaxHeight,
        decoration: InputDecoration(
          labelText: levelLabel,
          prefixIcon: isRootLevel
              ? null
              : Icon(
                  Icons.subdirectory_arrow_right,
                  size: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
        ),
        items: [
          if (levelAllowNull)
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                levelNullLabel,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          for (final category in options)
            DropdownMenuItem<String?>(
              value: category.id,
              child: Text(
                category.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) =>
            handleLevelSelectionChanged(value, parentCategory),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allCategoriesByID = <String, Category>{
      for (final category in categories) category.id: category,
    };
    final allChildrenByParent = Category.groupByParent(
      categories,
      allCategoriesByID,
    );

    final excludedIDs = collectExcludedIDs(allChildrenByParent);
    final eligibleCategories = categories
        .where((category) => !category.isArchived && !excludedIDs.contains(category.id))
        .toList(growable: false);
    final eligibleByID = <String, Category>{
      for (final category in eligibleCategories) category.id: category,
    };

    final childrenByParent = Category.groupByParent(
      eligibleCategories,
      eligibleByID,
    );

    final rootOptions = Category.sortList(childrenByParent[null] ?? const []);
    final selectedChain = buildSelectedAncestry(selectedCategoryID, eligibleByID);

    final levelDropdowns = <Widget>[
      buildLevelDropdown(
        context: context,
        depth: 0,
        options: rootOptions,
        selectedValue: selectedChain.isEmpty ? null : selectedChain.first.id,
        parentCategory: null,
      ),
    ];

    for (var depth = 0; depth < selectedChain.length; depth++) {
      final currentCategory = selectedChain[depth];
      final childOptions =
          Category.sortList(childrenByParent[currentCategory.id] ?? const []);
      if (childOptions.isEmpty) {
        break;
      }
      final nextSelectedID = depth + 1 < selectedChain.length
          ? selectedChain[depth + 1].id
          : null;
      levelDropdowns.add(
        buildLevelDropdown(
          context: context,
          depth: depth + 1,
          options: childOptions,
          selectedValue: nextSelectedID,
          parentCategory: currentCategory,
        ),
      );
    }

    return AnimatedSize(
      duration: AppMotion.standardDuration,
      curve: AppMotion.curve,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: levelDropdowns,
      ),
    );
  }
}
