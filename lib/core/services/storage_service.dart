import 'dart:async';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart'; // For debugPrint
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart'; 
import 'dart:io';

// ═══════════════════════════════════════════════════════════════
//  StorageService - Final Fixed & Optimized Version
// ═══════════════════════════════════════════════════════════════
/// خدمة لإدارة رفع الملفات إلى Cloudinary (أساسي) أو Supabase Storage (احتياطي).
/// تدعم إعادة المحاولة التلقائية وتخزين إعدادات Cloudinary مؤقتًا.
class StorageService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Cache لإعدادات Cloudinary لتجنب جلبها من Supabase في كل مرة.
  static Map<String, String>? _cloudinaryConfig;


  // ─── MIME Types ───────────────────────────────────────────────────────────
  /// يستنتج نوع MIME للملف بناءً على امتداده.
  static String _getMimeType(String path) {
    const types = {
      'pdf': 'application/pdf',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'avi': 'video/x-msvideo',
      'png': 'image/png',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'mp3': 'audio/mpeg',
      'wav': 'audio/wav',
      'svg': 'image/svg+xml',
    };
    final ext = path.toLowerCase().split('.').last;
    return types[ext] ?? 'application/octet-stream';
  }

  // ─── جلب إعدادات Cloudinary مع Cache ─────────────────────────────────────
  /// يجلب إعدادات Cloudinary من Supabase ويخزنها مؤقتًا.
  /// يعيد `null` إذا لم يتم العثور على الإعدادات أو كانت غير صالحة.
  Future<Map<String, String>?> _getCloudinaryConfig() async {
    if (_cloudinaryConfig != null) {
      return _cloudinaryConfig;
    }

    try {
      final cloudDoc = await _supabase
          .from('settings')
          .select('data')
          .eq('id', 'cloudinary')
          .maybeSingle();

      final data = cloudDoc?['data'] as Map<String, dynamic>? ?? {};
      final cloudName = data['cloudName']?.toString() ?? '';
      final uploadPreset = data['uploadPreset']?.toString() ?? '';

      if (cloudName.length > 3 && uploadPreset.length > 3) {
        _cloudinaryConfig = {
          'cloudName': cloudName,
          'uploadPreset': uploadPreset,
        };
        return _cloudinaryConfig;
      }
    } catch (e) {
      debugPrint('⚠️ فشل تحميل إعدادات Cloudinary: $e');
    }
    return null;
  }

  // ─── Retry تلقائي ─────────────────────────────────────────────────────────
  /// ينفذ دالة معينة مع إعادة محاولة تلقائية في حالة الفشل.
  /// [fn]: الدالة المراد تنفيذها.
  /// [maxAttempts]: الحد الأقصى لعدد المحاولات.
  /// [baseDelay]: التأخير الأساسي بين المحاولات.
  Future<T> _withRetry<T>(
    Future<T> Function() fn, {
    int maxAttempts = 3,
    Duration baseDelay = const Duration(seconds: 2),
  }) async {
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await fn();
      } catch (e) {
        if (attempt == maxAttempts) rethrow;
        final delay = baseDelay * attempt; // 2s, 4s, 6s
        debugPrint('🔄 إعادة محاولة $attempt/$maxAttempts...');
        await Future.delayed(delay);
      }
    }
    throw StateError('فشلت جميع المحاولات.');
  }

  // ─── المحرك الرئيسي لرفع البيانات ────────────────────────────────────────
  /// يرفع البيانات إلى Cloudinary أولاً، وإذا فشل، ينتقل إلى Supabase Storage.
  Future<String?> uploadData(
    dynamic data,
    String path, {
    void Function(double progress)? onProgress,
  }) async {
    // 1. التحقق من صحة المسار
    final cleanPath = path.trim();
    final pathParts = cleanPath.split('/');
    if (pathParts.length < 2 || pathParts.last.isEmpty) {
      throw ArgumentError('المسار يجب أن يكون بالصيغة: bucket/filename.ext');
    }

    final bucket = pathParts.first;
    final filePath = pathParts.skip(1).join('/');

    debugPrint('🚀 بدء الرفع → bucket: $bucket | path: $filePath');

    try {
      final isPdf = cleanPath.toLowerCase().endsWith('.pdf');

      // 1. محاولة الرفع إلى Cloudinary للصور والفيديوهات
      if (!isPdf) {
        final config = await _getCloudinaryConfig();
        if (config != null) {
          try {
            final cloudinaryUrl = await _withRetry(
              () async {
                final bytes = data is File ? await (data as File).readAsBytes() : (data as Uint8List);
                return _uploadToCloudinary(
                  bytes,
                  config['cloudName']!,
                  config['uploadPreset']!,
                  cleanPath,
                  onProgress: onProgress,
                );
              },
            );
            if (cloudinaryUrl != null) return cloudinaryUrl;
          } catch (e) {
            debugPrint('⚠️ فشل Cloudinary، الانتقال لـ Supabase: $e');
          }
        }
      }

      // 2. محاولة الرفع إلى Supabase Storage
      debugPrint('🔄 محاولة الرفع إلى Supabase Storage...');
      return await _withRetry(() async {
        if (data is File) {
          await _supabase.storage.from(bucket).upload(
            filePath,
            data,
            fileOptions: FileOptions(
              contentType: _getMimeType(cleanPath),
              upsert: true,
            ),
          );
        } else {
          await _supabase.storage.from(bucket).uploadBinary(
            filePath,
            data as Uint8List,
            fileOptions: FileOptions(
              contentType: _getMimeType(cleanPath),
              upsert: true,
            ),
          );
        }
        
        final url = _supabase.storage.from(bucket).getPublicUrl(filePath);
        try {
          final decodedUrl = Uri.decodeFull(url);
          return Uri.encodeFull(decodedUrl);
        } catch (_) {
          return url.replaceAll(' ', '%20');
        }
      });
    } catch (e) {
      debugPrint('❌ فشل الرفع الكلي: $e');
      rethrow;
    }
  }

  // ─── Cloudinary Upload Implementation ────────────────────────────────────
  Future<String?> _uploadToCloudinary(
    Uint8List data,
    String cloudName,
    String preset,
    String path, {
    void Function(double progress)? onProgress,
  }) async {
    final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/upload');

    final isPdf = path.toLowerCase().endsWith('.pdf');
    final isVideo = path.toLowerCase().contains('.mp4') || path.toLowerCase().contains('.mov');

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = preset
      ..fields['resource_type'] = isPdf ? 'raw' : (isVideo ? 'video' : 'image')
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        data,
        filename: path.split('/').last,
        contentType: MediaType.parse(_getMimeType(path)),
      ));

    final response = await request.send().timeout(
      const Duration(seconds: 600),
    );

    int received = 0;
    final total = response.contentLength ?? data.length;
    final buffer = StringBuffer();

    await response.stream.listen((chunk) {
      buffer.write(utf8.decode(chunk));
      received += chunk.length;
      onProgress?.call((received / total).clamp(0.0, 1.0));
    }).asFuture();

    if (response.statusCode == 200) {
      final json = jsonDecode(buffer.toString());
      return json['secure_url'] as String?;
    } else {
      throw 'Cloudinary Error: ${buffer.toString()}';
    }
  }

  /// واجهة مبسطة لرفع الملفات
  Future<String?> uploadFile(
    dynamic file,
    String path, {
    void Function(double progress)? onProgress,
  }) async {
    if (file is Uint8List || file is File) {
      return uploadData(file, path, onProgress: onProgress);
    }
    throw UnsupportedError('Unsupported file type: ${file.runtimeType}');
  }

  Future<String?> uploadByteData(String path, Uint8List data) => uploadData(data, path);

  Future<void> deleteFile(String? url) async {
    if (url == null || url.isEmpty) return;

    try {
      if (url.contains('supabase.co') || url.contains('/storage/v1/object/public/')) {
        final uri = Uri.parse(url);
        final pathSegments = uri.pathSegments;
        if (pathSegments.contains('public')) {
          final publicIdx = pathSegments.indexOf('public');
          if (pathSegments.length > publicIdx + 2) {
            final bucket = pathSegments[publicIdx + 1];
            final filePath = Uri.decodeFull(pathSegments.skip(publicIdx + 2).join('/'));
            await _supabase.storage.from(bucket).remove([filePath]);
          }
        }
      } else if (url.contains('cloudinary.com')) {
        // ✅ [CLOUDINARY] Call the secure deployed Edge Function to delete assets from Cloudinary
        debugPrint('🌐 Deleting asset from Cloudinary: $url');
        await _supabase.functions.invoke(
          'delete-cloudinary-asset',
          body: {'url': url},
        );
      }
    } catch (e) {
      debugPrint('⚠️ Failed to delete file: $e');
    }
  }

  static void clearConfigCache() {
    _cloudinaryConfig = null;
  }
}
