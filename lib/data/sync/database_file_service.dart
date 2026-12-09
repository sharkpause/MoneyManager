import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../core/result/result.dart';
import '../database/app_database.dart';

abstract class DatabaseFileService {
  Future<Result<String?>> exportSnapshotToUserChosenLocation();

  Future<Result<File?>> pickDatabaseFileForMerge();
}

class FileSelectorDatabaseFileService implements DatabaseFileService {
  const FileSelectorDatabaseFileService(this.database);

  final AppDatabase database;

  static const List<XTypeGroup> databaseTypeGroups = [
    XTypeGroup(
      label: 'SQLite Database',
      extensions: ['db', 'sqlite'],
      uniformTypeIdentifiers: [
        'public.database',
        'public.data',
        'public.item',
      ],
    ),
  ];

  @override
  Future<Result<String?>> exportSnapshotToUserChosenLocation() async {
    try {
      String? destinationPath;
      try {
        final saveLocation = await getSaveLocation(
          acceptedTypeGroups: databaseTypeGroups,
          suggestedName: 'money_manager_backup.db',
        );
        destinationPath = saveLocation?.path;
      } on UnimplementedError {
        // Mobile platforms without a save dialog fall back to the app documents directory.
        final documentsDirectory = await getApplicationDocumentsDirectory();
        destinationPath = path.join(
          documentsDirectory.path,
          'money_manager_backup.db',
        );
      }

      if (destinationPath == null) {
        return const Ok(null);
      }

      await database.exportSnapshot(File(destinationPath));
      return Ok(destinationPath);
    } catch (error) {
      return Err('Failed to export database snapshot.', error);
    }
  }

  @override
  Future<Result<File?>> pickDatabaseFileForMerge() async {
    try {
      final selectedFile = await openFile(
        acceptedTypeGroups: databaseTypeGroups,
      );
      if (selectedFile == null) {
        return const Ok(null);
      }
      return Ok(File(selectedFile.path));
    } catch (error) {
      return Err('Failed to pick database file.', error);
    }
  }
}
