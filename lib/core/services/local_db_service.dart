import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';

class LocalDatabaseService {
  static Database? _database;

  static Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  static Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'one_pixel_offline.db');

    return await openDatabase(
      path,
      version: 3, // Increment database version for schema changes
      onCreate: (db, version) async {
        // ── 1. Courses Table ──
        await db.execute('''
          CREATE TABLE courses (
            id TEXT PRIMARY KEY,
            title TEXT,
            data TEXT,
            last_accessed INTEGER
          )
        ''');

        // ── 2. Lesson Progress Table (For Offline Sync) ──
        await db.execute('''
          CREATE TABLE lesson_progress (
            lesson_id TEXT PRIMARY KEY,
            course_id TEXT,
            last_position INTEGER,
            is_synced INTEGER DEFAULT 0,
            updated_at TEXT
          )
        ''');

        // ── 3. Transactions Table (Offline View) ──
        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            user_id TEXT,
            amount REAL,
            type TEXT,
            description TEXT,
            timestamp TEXT,
            is_synced INTEGER DEFAULT 0
          )
        ''');

        // ── 4. Downloads Table (For Offline Content Management) ──
        await db.execute('''
          CREATE TABLE downloads (
            file_id TEXT PRIMARY KEY,
            original_file_name TEXT,
            local_path TEXT,
            download_status TEXT,
            progress REAL DEFAULT 0.0,
            download_url TEXT,
            created_at TEXT
          )
        ''');

        // ── 5. Downloaded Videos Table ──
        await db.execute('''
          CREATE TABLE downloaded_videos (
            video_id TEXT PRIMARY KEY,
            title TEXT,
            downloaded_at TEXT,
            is_synced INTEGER DEFAULT 1
          )
        ''');

        // ── 6. Exam Answers Table (For Offline Submission) ──
        await db.execute('''
          CREATE TABLE exam_answers (
            id TEXT PRIMARY KEY,
            exam_id TEXT,
            question_id TEXT,
            answer TEXT,
            answered_at TEXT,
            is_synced INTEGER DEFAULT 0
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE downloads (
              file_id TEXT PRIMARY KEY,
              original_file_name TEXT,
              local_path TEXT,
              download_status TEXT,
              progress REAL DEFAULT 0.0,
              download_url TEXT,
              created_at TEXT
            )
          ''');
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE downloaded_videos (
              video_id TEXT PRIMARY KEY,
              title TEXT,
              downloaded_at TEXT,
              is_synced INTEGER DEFAULT 1
            )
          ''');
          await db.execute('''
            CREATE TABLE exam_answers (
              id TEXT PRIMARY KEY,
              exam_id TEXT,
              question_id TEXT,
              answer TEXT,
              answered_at TEXT,
              is_synced INTEGER DEFAULT 0
            )
          ''');
          await db.execute('ALTER TABLE transactions ADD COLUMN is_synced INTEGER DEFAULT 0');
        }
      },
            description TEXT,
            timestamp TEXT
          )
        ''');

        // ── 4. Downloads Table (For Offline Content Management) ──
        await db.execute('''
          CREATE TABLE downloads (
            file_id TEXT PRIMARY KEY,
            original_file_name TEXT,
            local_path TEXT,
            download_status TEXT, -- 'pending', 'downloading', 'completed', 'failed'
            progress REAL DEFAULT 0.0,
            download_url TEXT,
            created_at TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Add downloads table if upgrading from version 1
          await db.execute('''
            CREATE TABLE downloads (
              file_id TEXT PRIMARY KEY,
              original_file_name TEXT,
              local_path TEXT,
              download_status TEXT, -- 'pending', 'downloading', 'completed', 'failed'
              progress REAL DEFAULT 0.0,
              download_url TEXT,
              created_at TEXT
            )
          ''');
        }
      },
    );
  }

  // ── Course Operations ──

  static Future<void> saveCourse(String id, String title, Map<String, dynamic> data) async {
    final db = await database;
    await db.insert(
      'courses',
      {
        'id': id,
        'title': title,
        'data': jsonEncode(data),
        'last_accessed': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<Map<String, dynamic>?> getCourse(String id) async {
    final db = await database;
    final maps = await db.query('courses', where: 'id = ?', whereArgs: [id]);
    if (maps.isNotEmpty) {
      return jsonDecode(maps.first['data'] as String);
    }
    return null;
  }

  // ── Progress Operations ──

  static Future<void> saveProgressLocally({
    required String lessonId,
    required String courseId,
    required int position,
  }) async {
    final db = await database;
    await db.insert(
      'lesson_progress',
      {
        'lesson_id': lessonId,
        'course_id': courseId,
        'last_position': position,
        'is_synced': 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<List<Map<String, dynamic>>> getUnsyncedProgress() async {
    final db = await database;
    return await db.query('lesson_progress', where: 'is_synced = 0');
  }

  static Future<void> markAsSynced(String lessonId) async {
    final db = await database;
    await db.update(
      'lesson_progress',
      {'is_synced': 1},
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
    );
  }

  static Future<void> insertTransaction(Map<String, dynamic> tx) async {
    final db = await database;
    await db.insert(
      'transactions',
      tx,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> saveVideoPosition(String playbackId, int position) async {
    final db = await database;
    await db.insert(
      'lesson_progress',
      {
        'lesson_id': playbackId,
        'last_position': position,
        'updated_at': DateTime.now().toIso8601String(),
        'is_synced': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<int> getVideoPosition(String playbackId) async {
    final db = await database;
    final maps = await db.query(
      'lesson_progress',
      where: 'lesson_id = ?',
      whereArgs: [playbackId],
    );
    if (maps.isNotEmpty) {
      return (maps.first['last_position'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  // ── Download Operations ──

  static Future<void> insertDownloadEntry({
    required String fileId,
    required String originalFileName,
    required String downloadUrl,
    String status = 'pending',
    double progress = 0.0,
    String? localPath,
  }) async {
    final db = await database;
    await db.insert(
      'downloads',
      {
        'file_id': fileId,
        'original_file_name': originalFileName,
        'local_path': localPath,
        'download_status': status,
        'progress': progress,
        'download_url': downloadUrl,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> updateDownloadStatus({
    required String fileId,
    String? status,
    double? progress,
    String? localPath,
  }) async {
    final db = await database;
    final Map<String, dynamic> updates = {};
    if (status != null) updates['download_status'] = status;
    if (progress != null) updates['progress'] = progress;
    if (localPath != null) updates['local_path'] = localPath;

    if (updates.isNotEmpty) {
      await db.update(
        'downloads',
        updates,
        where: 'file_id = ?',
        whereArgs: [fileId],
      );
    }
  }

  static Future<Map<String, dynamic>?> getDownloadEntry(String fileId) async {
    final db = await database;
    final maps = await db.query('downloads', where: 'file_id = ?', whereArgs: [fileId]);
    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  static Future<List<Map<String, dynamic>>> getAllDownloads() async {
    final db = await database;
    return await db.query('downloads', orderBy: 'created_at DESC');
  }

  static Future<void> deleteDownloadEntry(String fileId) async {
    final db = await database;
    await db.delete('downloads', where: 'file_id = ?', whereArgs: [fileId]);
  }

  static Future<void> clearAllDownloads() async {
    final db = await database;
    await db.delete('downloads');
  }
}
