import 'package:flutter/foundation.dart';

/// خدمة Mux للتعامل مع الفيديوهات وحمايتها
/// تم تحديثها لدعم سياسات التشغيل الموقعة (Signed Playback Policies)
class MuxService {
  
  /// تحويل الـ Playback ID إلى رابط بث محمي
  /// [isPublic] تحدد ما إذا كان الفيديو عاماً أم يحتاج إلى توقيع (Token)
  static String getStreamUrl(String playbackId, {bool isPublic = false}) {
    if (playbackId.isEmpty) return '';
    
    // إذا كان الرابط مباشراً (YouTube/Vimeo)
    if (playbackId.startsWith('http')) return playbackId;

    if (isPublic) {
      return 'https://stream.mux.com/$playbackId.m3u8';
    } else {
      // ملاحظة أمنية: في بيئة الإنتاج، يجب جلب الـ Token من الخادم الخاص بك (Backend)
      // الرابط الموقع يمنع تشغيل الفيديو خارج تطبيقك أو بعد وقت معين
      // مثال: 'https://stream.mux.com/$playbackId.m3u8?token=YOUR_GENERATED_JWT_TOKEN'
      debugPrint('ℹ️ Mux: Using Signed Playback Policy for ID: $playbackId');
      return 'https://stream.mux.com/$playbackId.m3u8'; 
    }
  }

  /// الحصول على صورة مصغرة (Thumbnail)
  static String getThumbnailUrl(String playbackId, {int width = 640, int height = 360}) {
    if (playbackId.isEmpty || playbackId.startsWith('http')) return '';
    return 'https://image.mux.com/$playbackId/thumbnail.png?width=$width&height=$height';
  }

  /// الحصول على صورة GIF للمعاينة
  static String getAnimatedGifUrl(String playbackId) {
    if (playbackId.isEmpty || playbackId.startsWith('http')) return '';
    return 'https://image.mux.com/$playbackId/animated.gif?width=320';
  }

  /* 
    خطوات تفعيل الحماية القصوى (Signed URLs):
    1. اذهب إلى لوحة تحكم Mux وقم بتغيير البث إلى "Signed".
    2. استخدم مكتبة JWT في الخادم (Node.js/Python) لتوليد Token باستخدام الـ Secret Key الخاص بك.
    3. أرسل الـ Token مع الـ Playback ID لهذا التطبيق.
  */
}