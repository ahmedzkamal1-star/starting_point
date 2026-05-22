import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../features/auth/models/user_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SupportService {
  static final _supabase = Supabase.instance.client;

  /// [V2 Architecture] تحصيل رقم الواتساب وفتح المحادثة بشكل معزول
  static Future<void> launchWhatsApp(UserModel? user) async {
    String phone = "201012345678"; // افتراضي للمنصة
    try {
      final res = await _supabase
          .from('app_settings')
          .select('value')
          .eq('key', 'support_whatsapp')
          .maybeSingle();
      
      if (res != null && res['value'] != null) {
        phone = res['value'];
      }
    } catch (e) {
      debugPrint('Error fetching support phone from Supabase: $e');
    }

    final userName = user?.name ?? 'طالب';
    final message = "مرحباً، أنا الطالب $userName، أرغب في الاستفسار عن...";
    
    // تنظيف الرقم وتصحيح الصيغة الدولية (E.164)
    String cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('0') && !cleanPhone.startsWith('20')) {
      cleanPhone = '20${cleanPhone.substring(1)}';
    } else if (cleanPhone.length == 11 && cleanPhone.startsWith('01')) {
      cleanPhone = '20$cleanPhone';
    }

    final url = "https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}";
    final uri = Uri.parse(url);
    
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// [V2 Architecture] إرسال شكوى بشكل آمن ومعزول
  Future<void> submitComplaint({
    required String userId,
    required String category,
    required String content,
  }) async {
    await _supabase.from('complaints').insert({
      'user_id': userId,
      'category': category,
      'content': content,
      'status': 'pending',
    });
  }
}

final supportServiceProvider = Provider<SupportService>((ref) => SupportService());
