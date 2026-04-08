import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

class OfflineService {
  static final Dio _dio = Dio();

  /// تحميل الفيديو وحفظه محلياً في مجلد مشفر
  static Future<String?> downloadVideo(String url, String videoId, Function(double) onProgress) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final offlinePath = '${directory.path}/.offline_vault';
      final savePath = '$offlinePath/$videoId.mp4';

      final dir = Directory(offlinePath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      await _dio.download(
        url,
        savePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            onProgress(received / total);
          }
        },
      );

      return savePath;
    } catch (e) {
      return null;
    }
  }

  /// التحقق مما إذا كان الفيديو متاحاً أوفلاين
  static Future<String?> getLocalVideoPath(String videoId) async {
    final directory = await getApplicationDocumentsDirectory();
    final savePath = '${directory.path}/.offline_vault/$videoId.mp4';
    final file = File(savePath);

    if (await file.exists()) {
      return savePath;
    }
    return null;
  }

  /// حذف فيديو محمل
  static Future<void> deleteOfflineVideo(String videoId) async {
    final path = await getLocalVideoPath(videoId);
    if (path != null) {
      await File(path).delete();
    }
  }
}
