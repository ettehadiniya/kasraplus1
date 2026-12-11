import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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

  static Future<String> _resolveDbFullPath() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final subDir = Directory(p.join(docsDir.path, 'KasraPlusData'));
        if (!await subDir.exists()) {
          await subDir.create(recursive: true);
        }
        return p.join(subDir.path, _dbName);
      } catch (_) {}
      try {
        final tempDir = await getTemporaryDirectory();
        final subDir = Directory(p.join(tempDir.path, 'KasraPlusData'));
        if (!await subDir.exists()) {
          await subDir.create(recursive: true);
        }
        return p.join(subDir.path, _dbName);
      } catch (_) {}
      final envAppData = Platform.environment['APPDATA'] ?? Platform.environment['LOCALAPPDATA'];
      if (envAppData != null && envAppData.trim().isNotEmpty) {
        final subDir = Directory(p.join(envAppData.trim(), 'KasraPlusData'));
        if (!await subDir.exists()) {
          await subDir.create(recursive: true);
        }
        return p.join(subDir.path, _dbName);
      }
    }
    final dbPath = await getDatabasesPath();
    return p.join(dbPath, _dbName);
  }

  static Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _ensureDesktopFfiIfNeeded();
    final fullPath = await _resolveDbFullPath();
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
      CREATE TABLE IF NOT EXISTS cards (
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
    await db.execute('CREATE INDEX IF NOT EXISTS idx_next_review ON cards(next_review_at)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_box ON cards(box)');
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
