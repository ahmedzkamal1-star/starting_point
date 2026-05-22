import 'dart:typed_data';
import 'storage_service.dart';

class CloudinaryService {
  final StorageService _storage = StorageService();
  
  /// رفع الملفات باستخدام نظام التخزين الموحد (StorageService)
  /// يحافظ على التوافق مع الكود القديم مع تحويل الرفع ليكون أكثر ذكاءً وأماناً
  Future<String?> uploadFile(Uint8List bytes, String fileName, {Function(double)? onProgress}) async {
    // نستخدم مجلد 'temp' للرفع المؤقت أو حسب الحاجة، StorageService سيتولى اختيار المحرك الأنسب (Cloudinary/Supabase)
    return _storage.uploadData(
      bytes, 
      'temp/$fileName', 
      onProgress: onProgress != null ? (p) => onProgress(p) : null,
    );
  }
}
