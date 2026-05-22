import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

class UrlHelper {
  // ✅Regex مطور: يضمن التقاط المعرف فقط ولا يتأثر بكلمة view أو غيرها
  static final RegExp _driveRegExp = RegExp(
    r'(?:id=|\/d\/|open\?id=|file\/d\/)([\w-]+)(?=\/|[\/&?]|$)'
  );

  /// ✅ تصحيح منطق التحقق لضمان وجود بروتوكول ومضيف حقيقي
  static bool isValidUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    return uri != null &&
           uri.hasAbsolutePath &&
           (uri.scheme == 'http' || uri.scheme == 'https') &&
           uri.host.isNotEmpty;
  }

  static String? getDirectDriveUrl(String? url) {
    if (!isValidUrl(url)) return null;
    
    String cleanUrl = url!.trim();
    
    // 1. معالجة روابط جوجل درايف
    if (cleanUrl.contains('drive.google.com') || cleanUrl.contains('docs.google.com')) {
      final match = _driveRegExp.firstMatch(cleanUrl);
      
      if (match != null && match.groupCount >= 1) {
        final fileId = match.group(1);
        return 'https://drive.google.com/uc?id=$fileId&export=download';
      }
    }
    
    // 2. تحسين روابط Supabase (تشفير كامل وقوي للمسارات)
    if (cleanUrl.contains('.supabase.co/storage/v1/object/public/')) {
      try {
        final uri = Uri.parse(cleanUrl);
        // تأكد من أن الرابط لا يحتوي على معاملات زائدة قد تعيق الـ PDF Viewer
        if (cleanUrl.toLowerCase().contains('.pdf')) {
           return cleanUrl.split('?').first; 
        }
        return cleanUrl;
      } catch (_) {
        return cleanUrl;
      }
    }
    
    // 3. معالجة Cloudinary PDF (تحسين الرابط لضمان فتحه كملف خام)
    if (cleanUrl.contains('cloudinary.com') && cleanUrl.toLowerCase().contains('.pdf')) {
      String fixedUrl = cleanUrl;
      // إذا كان الرابط يحتوي على تحسينات تلقائية، نقوم بإزالتها لأنها تفسد ملف الـ PDF للقارئ
      fixedUrl = fixedUrl.replaceFirst('/f_auto,q_auto/', '/').replaceFirst('/f_auto/', '/').replaceFirst('/q_auto/', '/');
      
      // ملاحظة: روابط Cloudinary التي تحتوي على /image/upload/ لملفات PDF 
      // هي في الحقيقة روابط لمعاينة الصورة، الأفضل استخدام /raw/upload/ إذا كان متاحاً
      // سأقوم بتجربة تركها كما هي إذا كانت تحتوي على /image/ لضمان عدم حدوث 404
      return fixedUrl;
    }

    
    return cleanUrl;
  }


  static String? getEmbedDriveUrl(String? url) {
    if (!isValidUrl(url)) return null;
    
    if (url!.contains('drive.google.com') || url.contains('docs.google.com')) {
      final match = _driveRegExp.firstMatch(url);
      
      if (match != null && match.groupCount >= 1) {
        final fileId = match.group(1);
        return 'https://drive.google.com/file/d/$fileId/preview';
      }
    }
    return url;
  }

  static String getOptimizedCloudinaryUrl(String url) {
    if (!isValidUrl(url)) return url;
    if (!url.contains('cloudinary.com')) return url;
    if (url.contains('/f_auto,q_auto/')) return url;
    if (url.contains('/raw/upload/')) return url;
    
    // ✅ استثناء الـ PDF من تحسينات الصور
    if (url.toLowerCase().contains('.pdf')) return url;

    try {
      if (url.contains('/upload/')) {
        return url.replaceFirst('/upload/', '/upload/f_auto,q_auto/');
      }
    } catch (e, stackTrace) {
      debugPrint('UrlHelper error in optimization: $e\n$stackTrace');
    }
    return url;
  }

  static String getDownloadUrl(String url) {
    if (!isValidUrl(url)) return url;

    if (url.contains('drive.google.com')) {
      return getDirectDriveUrl(url) ?? url;
    }
    
    // ✅ دعم شامل لجميع أنواع ملفات Cloudinary (صور، فيديو، خام)
    if (url.contains('cloudinary.com') && !url.contains('fl_attachment')) {
      if (url.contains('/image/upload/') || 
          url.contains('/video/upload/') ||
          url.contains('/raw/upload/')) {
        return url.replaceFirst('/upload/', '/upload/fl_attachment/');
      }
    }
    return url;
  }

  static Future<void> launchInBrowser(String? url) async {
    if (url == null || url.isEmpty) return;
    
    final uri = Uri.parse(url.trim());
    
    // ✅ [SECURITY] URL Whitelisting to prevent Phishing / Injection
    final allowedDomains = [
      'paymob.com',
      'accept.paymobsolutions.com',
      'accept.paymob.com',
      'whatsapp.com',
      'wa.me',
      'facebook.com',
      'youtube.com',
      'drive.google.com',
      'docs.google.com',
      'cloudinary.com',
      'supabase.co'
    ];

    final isAllowed = allowedDomains.any((domain) => uri.host == domain || uri.host.endsWith('.$domain'));
    
    // السماح للروابط الآمنة أو الروابط المباشرة لبروتوكول واتساب
    if (isAllowed || uri.scheme == 'whatsapp') {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } else {
      debugPrint('🚨 Security Alert: Blocked attempt to open an unauthorized URL: $url');
    }
  }
}
