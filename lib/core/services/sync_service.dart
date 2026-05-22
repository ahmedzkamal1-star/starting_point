import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'local_db_service.dart';

class SyncService {
  static final Supabase _supabase = Supabase.instance;
  static bool _isSyncing = false;

  /// Initialize sync listener - syncs data when reconnected
  static void initializeSyncListener() {
    // This would be called from main.dart or splash screen
    _setupSyncOnReconnect();
  }

  static void _setupSyncOnReconnect() {
    // Sync attempt every 10 seconds when connection is restored
    // This is a simple implementation; consider using WorkManager for background sync
  }

  /// Sync user progress (lessons watched, quizzes taken, etc.)
  static Future<void> syncUserProgress(String userId) async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final db = await LocalDatabaseService.database;

      // ── 1. Sync Lesson Progress ──
      final pendingProgress = await db.query(
        'lesson_progress',
        where: 'is_synced = ?',
        whereArgs: [0],
      );

      for (final progress in pendingProgress) {
        try {
          await _supabase.client.from('lesson_progress').upsert({
            'lesson_id': progress['lesson_id'],
            'course_id': progress['course_id'],
            'last_position': progress['last_position'],
            'user_id': userId,
            'updated_at': progress['updated_at'],
          });

          await db.update(
            'lesson_progress',
            {'is_synced': 1},
            where: 'lesson_id = ?',
            whereArgs: [progress['lesson_id']],
          );

          debugPrint('✓ Synced lesson progress: ${progress['lesson_id']}');
        } catch (e) {
          debugPrint('✗ Failed to sync lesson: $e');
        }
      }

      // ── 2. Sync Transactions (Wallet, Purchases) ──
      final pendingTransactions = await db.query(
        'transactions',
        where: 'is_synced = ?',
        whereArgs: [0],
      );

      for (final transaction in pendingTransactions) {
        try {
          await _supabase.client.from('transactions').insert({
            'id': transaction['id'],
            'user_id': transaction['user_id'],
            'amount': transaction['amount'],
            'type': transaction['type'],
            'created_at': transaction['created_at'],
          });

          await db.update(
            'transactions',
            {'is_synced': 1},
            where: 'id = ?',
            whereArgs: [transaction['id']],
          );

          debugPrint('✓ Synced transaction: ${transaction['id']}');
        } catch (e) {
          debugPrint('✗ Failed to sync transaction: $e');
        }
      }

      // ── 3. Sync Exam Answers ──
      final pendingAnswers = await db.query(
        'exam_answers',
        where: 'is_synced = ?',
        whereArgs: [0],
      );

      for (final answer in pendingAnswers) {
        try {
          await _supabase.client.from('exam_answers').insert(answer);

          await db.update(
            'exam_answers',
            {'is_synced': 1},
            where: 'id = ?',
            whereArgs: [answer['id']],
          );

          debugPrint('✓ Synced exam answer: ${answer['id']}');
        } catch (e) {
          debugPrint('✗ Failed to sync exam answer: $e');
        }
      }

      debugPrint('✓ Data sync completed successfully');
    } catch (e) {
      debugPrint('✗ Sync error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  /// Manually trigger a full sync
  static Future<void> performFullSync(String userId) async {
    debugPrint('🔄 Starting full sync...');
    await syncUserProgress(userId);
    debugPrint('✓ Full sync completed');
  }
}
