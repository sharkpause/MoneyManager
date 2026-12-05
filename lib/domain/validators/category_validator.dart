import '../../core/result/result.dart';
import '../entities/category.dart';
import '../entities/ledger_data.dart';

abstract final class CategoryValidator {
  static Result<void> validate(Category category, LedgerData ledger) {
    if (category.name.trim().isEmpty) {
      return const Err('Category name cannot be empty.');
    }

    final parentID = category.parentID;
    if (parentID == null) {
      return const Ok(null);
    }

    if (parentID == category.id) {
      return const Err('A category cannot be its own parent.');
    }

    if (!ledger.categoriesByID.containsKey(parentID)) {
      return Err('Parent category "$parentID" does not exist.');
    }

    // Track visited ancestors so cyclic parent chains are rejected before saving.
    final visitedCategoryIDs = <String>{category.id};
    String? cursorID = parentID;
    while (cursorID != null) {
      if (!visitedCategoryIDs.add(cursorID)) {
        return const Err('Category parent chain contains a cycle.');
      }
      cursorID = ledger.categoriesByID[cursorID]?.parentID;
    }

    return const Ok(null);
  }
}
