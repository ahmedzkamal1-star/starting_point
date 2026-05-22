import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:one_pixel/core/services/offline_service.dart';
import 'local_db_service.dart';

class VideoOfflineManager {
  static final Connectivity _connectivity = Connectivity();

  /// Download video for offline viewing
  static Future<bool> downloadVideoForOffline(
    String videoUrl,
    String videoId,
    String videoTitle,
    Function(double) onProgress,
  ) async {
    try {
      debugPrint('📥 Downloading video: $videoTitle');
      
      final result = await OfflineService.downloadFile(
        videoUrl,
        videoId,
        videoTitle,
        onProgress,
      );

      if (result != null) {
        // Store metadata in local database
        final db = await LocalDatabaseService.database;
        await db.insert(
          'downloaded_videos',
          {
            'video_id': videoId,
            'title': videoTitle,
            'downloaded_at': DateTime.now().toIso8601String(),
            'is_synced': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        
        debugPrint('✓ Video saved: $videoTitle');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('✗ Video download failed: $e');
      return false;
    }
  }

  /// Check if video is available offline
  static Future<bool> isVideoAvailableOffline(String videoId) async {
    try {
      final isCached = await OfflineService.isFileCached(videoId);
      return isCached;
    } catch (e) {
      debugPrint('Error checking video cache: $e');
      return false;
    }
  }

  /// Get list of downloaded videos
  static Future<List<Map<String, dynamic>>> getDownloadedVideos() async {
    try {
      final db = await LocalDatabaseService.database;
      return await db.query('downloaded_videos');
    } catch (e) {
      debugPrint('Error getting downloaded videos: $e');
      return [];
    }
  }

  /// Delete a downloaded video
  static Future<void> deleteDownloadedVideo(String videoId) async {
    try {
      final db = await LocalDatabaseService.database;
      await db.delete(
        'downloaded_videos',
        where: 'video_id = ?',
        whereArgs: [videoId],
      );
      debugPrint('✓ Video deleted: $videoId');
    } catch (e) {
      debugPrint('Error deleting video: $e');
    }
  }

  /// Get current connectivity status
  static Future<bool> isOnline() async {
    final result = await _connectivity.checkConnectivity();
    return result != ConnectivityResult.none;
  }

  /// Listen to connectivity changes
  static Stream<bool> connectivityStatus() {
    return _connectivity.onConnectivityChanged.map(
      (result) => result != ConnectivityResult.none,
    );
  }
}
