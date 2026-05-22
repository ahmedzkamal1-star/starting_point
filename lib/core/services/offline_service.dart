import 'dart:io';
import 'dart:typed_data';
import 'dart:async'; // Add this for StreamTransformer
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // For secure key storage
import 'package:path/path.dart' as p; // For path manipulation

import 'package:one_pixel/core/services/local_db_service.dart';

class OfflineService {
  static final Dio _dio = Dio();
  static const String _vaultName = '.vault_secure';
  static const _secureStorage = FlutterSecureStorage();

  static const List<int> _encryptionKey = [0x53, 0x54, 0x41, 0x52, 0x54, 0x41, 0x42, 0x43, 0x44, 0x45, 0x46, 0x47, 0x48, 0x49, 0x4A, 0x4B]; // 16-byte key for better XOR

  static Future<String> _getVaultPath() async {
    final directory = await getApplicationDocumentsDirectory();
    final path = p.join(directory.path, _vaultName);
    final vault = Directory(path);
    if (!await vault.exists()) {
      await vault.create(recursive: true);
      // إضافة ملف .nomedia لمنع ظهور الملفات في معرض الصور على أندرويد
      if (Platform.isAndroid) {
        final noMediaFile = File(p.join(path, '.nomedia'));
        if (!await noMediaFile.exists()) {
          await noMediaFile.create();
        }
      }
    }
    return path;
  }

  /// Check if a file is cached locally
  static Future<bool> isFileCached(String fileId) async {
    try {
      final vaultPath = await _getVaultPath();
      final encryptedFilePath = p.join(vaultPath, '$fileId.enc');
      final file = File(encryptedFilePath);
      return await file.exists();
    } catch (e) {
      debugPrint('Error checking cache: $e');
      return false;
    }
  }

  /// تحميل ملف مع تشفيره فورياً لضمان الحماية وتجنب مشاكل الذاكرة (OOM)
  static Future<String?> downloadFile(
    String url, 
    String fileId, // استخدام fileId ليكون معرف فريد للملف في قاعدة البيانات
    String originalFileName, // اسم الملف الأصلي لتخزينه في قاعدة البيانات
    Function(double) onProgress,
  ) async {
    try {
      final vaultPath = await _getVaultPath();
      final tempFilePath = p.join(vaultPath, 'temp_$fileId'); // ملف مؤقت للتحميل
      final encryptedFilePath = p.join(vaultPath, '$fileId.enc'); // ملف مشفر نهائي

      // التحقق من وجود ملف مؤقت لاستئناف التحميل
      int startByte = 0;
      final tempFile = File(tempFilePath);
      if (await tempFile.exists()) {
        startByte = await tempFile.length();
        debugPrint('Resuming download from $startByte bytes for $fileId');
      }

      // 1. تحميل الملف كـ Stream لتجنب مشاكل الذاكرة
      final response = await _dio.get(
        url,
        options: Options(
          responseType: ResponseType.stream,
          headers: {'range': 'bytes=$startByte-'},
        ),
        onReceiveProgress: (received, total) {
          if (total != -1) {
            onProgress((startByte + received) / (startByte + total));
          } else {
            onProgress(received / (received + 1)); // Fallback if total is unknown
          }
        },
      );

      if (response.statusCode != 200 && response.statusCode != 206) {
        throw Exception('Failed to download file: ${response.statusCode}');
      }

      final sink = tempFile.openSync(mode: FileMode.append);
      await for (var chunk in response.data!.stream) {
        sink.writeFromSync(chunk);
      }
      await sink.close();

      // 2. تشفير الملف باستخدام Stream لتجنب مشاكل الذاكرة
      final sourceFile = File(tempFilePath);
      final encryptedFile = File(encryptedFilePath);
      final sourceStream = sourceFile.openRead();
      final encryptedSink = encryptedFile.openWrite();

      int keyIndex = 0;
      await for (var chunk in sourceStream) {
        final encryptedChunk = Uint8List(chunk.length);
        for (int i = 0; i < chunk.length; i++) {
          encryptedChunk[i] = chunk[i] ^ _encryptionKey[keyIndex % _encryptionKey.length];
          keyIndex++;
        }
        encryptedSink.add(encryptedChunk);
      }
      await encryptedSink.close();

      // 3. حذف الملف المؤقت الخام
      await sourceFile.delete();

      // 4. تحديث قاعدة البيانات المحلية بحالة التحميل
      await LocalDatabaseService.updateDownloadStatus(
        fileId: fileId,
        status: 'completed',
        localPath: encryptedFilePath,
      );

      return encryptedFilePath;
    } catch (e) {
      debugPrint('Offline Download Error: $e');
      await LocalDatabaseService.updateDownloadStatus(fileId: fileId, status: 'failed');
      return null;
    }
  }

  /// فك تشفير الملف وقراءته كـ Stream
  static Stream<Uint8List>? decryptFileStream(String encryptedFilePath) {
    try {
      final encryptedFile = File(encryptedFilePath);
      if (!encryptedFile.existsSync()) {
        debugPrint('Encrypted file not found: $encryptedFilePath');
        return null;
      }

      final sourceStream = encryptedFile.openRead();
      int keyIndex = 0;

      return sourceStream.transform(StreamTransformer.fromHandlers(
        handleData: (data, sink) {
          final decryptedChunk = Uint8List(data.length);
          for (int i = 0; i < data.length; i++) {
            decryptedChunk[i] = data[i] ^ _encryptionKey[keyIndex % _encryptionKey.length];
            keyIndex++;
          }
          sink.add(decryptedChunk);
        },
        handleError: (error, stackTrace, sink) {
          debugPrint('Decryption Stream Error: $error');
          sink.addError(error, stackTrace);
        },
      ));
    } catch (e) {
      debugPrint('Decrypt File Stream Error: $e');
      return null;
    }
  }

  /// الحصول على مسار الملف المشفر والتأكد من وجوده
  static Future<String?> getLocalPath(String fileId) async {
    try {
      final vaultPath = await _getVaultPath();
      final encryptedFilePath = p.join(vaultPath, '$fileId.enc');
      
      final file = File(encryptedFilePath);
      if (await file.exists() && await file.length() > 0) {
        return encryptedFilePath;
      }
    } catch (_) {}
    return null;
  }

  /// حذف ملف من الخزنة
  static Future<void> deleteFile(String fileId) async {
    try {
      final vaultPath = await _getVaultPath();
      final encryptedFilePath = p.join(vaultPath, '$fileId.enc');
      final tempFilePath = p.join(vaultPath, 'temp_$fileId');

      final file = File(encryptedFilePath);
      if (await file.exists()) {
        await file.delete();
      }
      final temp = File(tempFilePath);
      if (await temp.exists()) {
        await temp.delete();
      }
      await LocalDatabaseService.deleteDownloadEntry(fileId);
    } catch (e) {
      debugPrint('Error deleting file: $e');
    }
  }

  /// مسح جميع الملفات المحملة
  static Future<void> clearAllDownloads() async {
    try {
      final vaultPath = await _getVaultPath();
      final vaultDir = Directory(vaultPath);
      if (await vaultDir.exists()) {
        await vaultDir.delete(recursive: true);
      }
      await LocalDatabaseService.clearAllDownloads();
    } catch (e) {
      debugPrint('Error clearing all downloads: $e');
    }
  }
}
