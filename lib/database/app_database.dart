import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Add platform-specific imports
import 'package:path_provider/path_provider.dart';

import 'car_action_table.dart';
import 'car_master_table.dart';

class AppDatabase {
  static Database? _db;
  static const String _databaseName = "repo_app.db";

  // Get database instance
  static Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  // Initialize database
  static Future<Database> _initDB() async {
    // Initialize FFI for desktop platforms
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    // Get proper database path for all platforms
    final dbPath = await _getDatabasePath();
    final path = join(dbPath, _databaseName);

    print("🚀 Database path: $path");

    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
      onOpen: (db) async {
        // Enable foreign keys
        await db.execute('PRAGMA foreign_keys = ON');
        print("✅ Database opened successfully");
      },
    );
  }

  // Get proper database path for all platforms
  static Future<String> _getDatabasePath() async {
    try {
      // For Android and iOS - use getDatabasesPath
      if (Platform.isAndroid || Platform.isIOS) {
        return await getDatabasesPath();
      }

      // For desktop platforms - use application documents directory
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        // Get application documents directory
        final Directory appDocDir;

        if (Platform.isWindows) {
          // Windows: Use documents directory
          final documents = await getApplicationDocumentsDirectory();
          appDocDir = Directory(join(documents.path, 'RepoMaster'));
        } else if (Platform.isLinux) {
          // Linux: Use .local/share
          final documents = await getApplicationSupportDirectory();
          appDocDir = Directory(join(documents.path, 'RepoMaster'));
        } else if (Platform.isMacOS) {
          // macOS: Use Application Support
          final appSupport = await getApplicationSupportDirectory();
          appDocDir = Directory(join(appSupport.path, 'RepoMaster'));
        } else {
          // Fallback for other platforms
          final documents = await getApplicationDocumentsDirectory();
          appDocDir = Directory(join(documents.path, 'RepoMaster'));
        }

        // Create directory if it doesn't exist
        if (!await appDocDir.exists()) {
          await appDocDir.create(recursive: true);
          print("📁 Created app directory: ${appDocDir.path}");
        }

        return appDocDir.path;
      }

      // Fallback for other platforms
      return await getDatabasesPath();
    } catch (e) {
      print("⚠️ Error getting database path: $e");
      // Fallback to current directory
      return Directory.current.path;
    }
  }

  // Create tables
  static Future<void> _onCreate(Database db, int version) async {
    await db.execute(CarMasterTable.createTable);
    await db.execute(CarActionTable.createTable);

    // Create indexes
    await db.execute(CarActionTable.createIndex);
    print("✅ Database tables created with indexes");
  }

  // Check if database is writable
  static Future<bool> isDatabaseWritable() async {
    try {
      final db = await database;

      // Try to create a test table and insert data
      await db.execute('''
        CREATE TABLE IF NOT EXISTS _write_test (
          id INTEGER PRIMARY KEY,
          timestamp TEXT
        )
      ''');

      final now = DateTime.now().toIso8601String();
      await db.insert('_write_test', {'timestamp': now});
      await db.delete('_write_test');
      await db.execute('DROP TABLE IF EXISTS _write_test');

      return true;
    } catch (e) {
      print("❌ Database not writable: $e");
      return false;
    }
  }

  // DELETE ENTIRE DATABASE FILE
  static Future<void> deleteDatabase() async {
    try {
      if (_db != null) {
        await _db!.close();
        _db = null;
      }

      final dbPath = await _getDatabasePath();
      final path = join(dbPath, _databaseName);

      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        print("🗑️ Database file deleted: $path");
      } else {
        print("⚠️ Database file doesn't exist: $path");
      }
    } catch (e) {
      print("❌ Error deleting database: $e");

      // If permission error, try to initialize in new location
      if (e.toString().contains('Permission denied') ||
          e.toString().contains('readonly')) {
        print("🚨 Permission error - database might be in protected location");

        // Force reinitialization
        _db = null;
        await database; // This will create in new location
      }

      rethrow;
    }
  }

  // GET DATABASE INFO
  static Future<Map<String, dynamic>> getDatabaseInfo() async {
    try {
      final dbPath = await _getDatabasePath();
      final path = join(dbPath, _databaseName);
      final file = File(path);

      final exists = await file.exists();
      final size = exists ? await file.length() : 0;

      // Check if writable
      final writable = await isDatabaseWritable();

      // Get table counts
      int carCount = 0;
      int actionCount = 0;

      if (exists) {
        final db = await database;
        carCount = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${CarMasterTable.tableName}')
        ) ?? 0;

        actionCount = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${CarActionTable.tableName}')
        ) ?? 0;
      }

      return {
        'path': path,
        'exists': exists,
        'writable': writable,
        'size_bytes': size,
        'size_mb': (size / (1024 * 1024)).toStringAsFixed(2),
        'car_count': carCount,
        'action_count': actionCount,
        'total_records': carCount + actionCount,
        'platform': Platform.operatingSystem,
        'platform_version': Platform.operatingSystemVersion,
      };
    } catch (e) {
      return {
        'error': e.toString(),
        'path': 'Unknown',
        'exists': false,
        'writable': false,
      };
    }
  }

  // CLOSE DATABASE CONNECTION
  static Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
      print("🔌 Database connection closed");
    }
  }

  // CHECK IF DATABASE EXISTS
  static Future<bool> databaseExists() async {
    try {
      final dbPath = await _getDatabasePath();
      final path = join(dbPath, _databaseName);
      return await File(path).exists();
    } catch (e) {
      print("❌ Error checking database existence: $e");
      return false;
    }
  }

  // BACKUP DATABASE
  static Future<void> backupDatabase(String backupName) async {
    try {
      final dbPath = await _getDatabasePath();
      final sourcePath = join(dbPath, _databaseName);
      final backupPath = join(dbPath, '$backupName.db');

      final sourceFile = File(sourcePath);
      if (await sourceFile.exists()) {
        await sourceFile.copy(backupPath);
        print("💾 Database backed up to: $backupPath");
      } else {
        print("⚠️ No database to backup");
      }
    } catch (e) {
      print("❌ Error backing up database: $e");
    }
  }

  // RESTORE FROM BACKUP
  static Future<void> restoreFromBackup(String backupName) async {
    try {
      final dbPath = await _getDatabasePath();
      final backupPath = join(dbPath, '$backupName.db');
      final targetPath = join(dbPath, _databaseName);

      final backupFile = File(backupPath);
      if (await backupFile.exists()) {
        // Close current connection
        await close();

        // Delete current database
        final currentFile = File(targetPath);
        if (await currentFile.exists()) {
          await currentFile.delete();
        }

        // Copy backup to current
        await backupFile.copy(targetPath);

        // Reinitialize
        _db = await _initDB();

        print("🔄 Database restored from backup: $backupName");
      } else {
        print("⚠️ Backup file not found: $backupPath");
      }
    } catch (e) {
      print("❌ Error restoring database: $e");
    }
  }

  // DELETE AND RECREATE DATABASE
  static Future<void> resetDatabase() async {
    try {
      print("🔄 Resetting database...");

      // 1. Close and delete existing database
      await deleteDatabase();

      // 2. Recreate database
      _db = await _initDB();

      print("✅ Database reset complete - fresh start!");
    } catch (e) {
      print("❌ Error resetting database: $e");
      rethrow;
    }
  }

  // DROP ALL TABLES (without deleting file)
  static Future<void> dropAllTables() async {
    final db = await database;

    try {
      await db.transaction((txn) async {
        await txn.execute('DROP TABLE IF EXISTS ${CarActionTable.tableName}');
        await txn.execute('DROP TABLE IF EXISTS ${CarMasterTable.tableName}');
      });

      print("🗑️ All tables dropped");

      // Recreate tables
      await _onCreate(db, 1);

      print("✅ Tables recreated");
    } catch (e) {
      print("❌ Error dropping tables: $e");
      rethrow;
    }
  }

  // Get database status with more details
  static Future<Map<String, dynamic>> getDatabaseStatus() async {
    try {
      final info = await getDatabaseInfo();
      final db = await database;

      return {
        'status': 'ok',
        'database_initialized': _db != null,
        'database_open': db.isOpen,
        'path': info['path'],
        'writable': info['writable'],
        'exists': info['exists'],
        'tables': {
          'car_master': info['car_count'],
          'car_actions': info['action_count'],
        },
        'platform': info['platform'],
        'ffi_initialized': Platform.isWindows || Platform.isLinux || Platform.isMacOS,
      };
    } catch (e) {
      return {
        'status': 'error',
        'error': e.toString(),
        'platform': Platform.operatingSystem,
      };
    }
  }

  // Initialize with retry for robustness
  static Future<Database> initializeWithRetry({int maxRetries = 3}) async {
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        print("🔄 Database initialization attempt $attempt/$maxRetries");

        // Close existing connection
        if (_db != null) {
          await _db!.close();
          _db = null;
        }

        // Initialize new connection
        _db = await _initDB();

        // Verify it's writable
        if (await isDatabaseWritable()) {
          print("✅ Database initialized successfully on attempt $attempt");
          return _db!;
        }

        print("⚠️ Database not writable, retrying...");
        await Future.delayed(Duration(seconds: 1));

      } catch (e) {
        print("❌ Attempt $attempt failed: $e");
        if (attempt == maxRetries) {
          throw Exception("Failed to initialize database after $maxRetries attempts: $e");
        }
        await Future.delayed(Duration(seconds: 2));
      }
    }

    throw Exception("Failed to initialize writable database");
  }
}