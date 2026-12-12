import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    Assets,
    Obligations,
    Events,
    JournalEntries,
    Budgets,
    LocalSyncMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  static const String databaseName = 'money_manager';
  static const String defaultDatabaseFileName = 'money_manager.sqlite';
  static const String databasePathEnvVar = 'MONEY_MANAGER_DB_PATH';

  AppDatabase(super.executor);

  factory AppDatabase.openDefault() {
    return AppDatabase(
      driftDatabase(
        name: databaseName,
        native: const DriftNativeOptions(
          databasePath: resolveDatabasePath,
        ),
      ),
    );
  }

  static String? resolveConfiguredDatabasePath({
    Map<String, String>? environment,
  }) {
    final activeEnvironment = environment ?? Platform.environment;
    final configuredRaw = activeEnvironment[databasePathEnvVar]?.trim();
    if (configuredRaw == null || configuredRaw.isEmpty) {
      return null;
    }

    var expandedPath = configuredRaw;
    final homeDirectory =
        activeEnvironment['HOME'] ?? activeEnvironment['USERPROFILE'];
    if (homeDirectory != null && homeDirectory.isNotEmpty) {
      if (expandedPath == '~') {
        expandedPath = homeDirectory;
      } else if (expandedPath.startsWith('~/') ||
          expandedPath.startsWith(r'~\')) {
        expandedPath = path.join(homeDirectory, expandedPath.substring(2));
      }
    }

    final normalizedPath = path.normalize(expandedPath);
    final lowerExtension = path.extension(normalizedPath).toLowerCase();
    final isDatabaseFileExtension = lowerExtension == '.sqlite' ||
        lowerExtension == '.sqlite3' ||
        lowerExtension == '.db';
    final isExistingFile =
        FileSystemEntity.typeSync(normalizedPath) == FileSystemEntityType.file;

    if (isDatabaseFileExtension || isExistingFile) {
      return normalizedPath;
    }
    return path.join(normalizedPath, defaultDatabaseFileName);
  }

  static Future<String> resolveDatabasePath({
    Map<String, String>? environment,
    bool? isLinuxPlatform,
  }) async {
    final configuredPath =
        resolveConfiguredDatabasePath(environment: environment);
    if (configuredPath != null) {
      final parentDirectory = File(configuredPath).parent;
      if (!parentDirectory.existsSync()) {
        parentDirectory.createSync(recursive: true);
      }
      return configuredPath;
    }

    final useLinuxSupportDirectory = isLinuxPlatform ?? Platform.isLinux;
    final baseDirectory = useLinuxSupportDirectory
        ? await getApplicationSupportDirectory()
        : await getApplicationDocumentsDirectory();
    if (!baseDirectory.existsSync()) {
      baseDirectory.createSync(recursive: true);
    }
    return path.join(baseDirectory.path, defaultDatabaseFileName);
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.createTable(budgets);
          }
        },
        beforeOpen: (details) async {
          // SQLite leaves foreign-key enforcement off by default on each connection.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> exportSnapshot(File targetFile) async {
    if (!targetFile.parent.existsSync()) {
      targetFile.parent.createSync(recursive: true);
    }
    // SQLite VACUUM INTO errors if the destination path already exists.
    if (targetFile.existsSync()) {
      targetFile.deleteSync();
    }
    await customStatement('VACUUM INTO ?', [targetFile.path]);
  }
}
