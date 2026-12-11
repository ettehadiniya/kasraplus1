import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static const String _dbName = 'kasra_leitner_box.db';
  static const int _dbVersion = 1;

  static Database? _database;
  static bool _ffiInitialized = false;

  static void _ensureDesktopFfiIfNeeded() {
    if (kIsWeb) return;
    if (!_ffiInitialized &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  static Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _ensureDesktopFfiIfNeeded();
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);
    _database = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _database!;
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE cards (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL UNIQUE,
        book_name TEXT NOT NULL DEFAULT '',
        module_number TEXT NOT NULL DEFAULT '',
        tag TEXT NOT NULL DEFAULT '',
        question TEXT NOT NULL,
        answer TEXT NOT NULL,
        example_en TEXT NOT NULL DEFAULT '',
        example_fa TEXT NOT NULL DEFAULT '',
        box INTEGER NOT NULL DEFAULT 0,
        next_review_at INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        correct_streak INTEGER NOT NULL DEFAULT 0,
        is_mastered INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_next_review ON cards(next_review_at)');
    await db.execute('CREATE INDEX idx_box ON cards(box)');
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 1) {
      await _onCreate(db, newVersion);
    }
  }

  static Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
