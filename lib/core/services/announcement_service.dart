import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class AnnouncementService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// إرسال إعلان عام لجميع المستخدمين
  Future<void> sendAnnouncement({
    required String title,
    required String message,
    String type = 'announcement',
  }) async {
    try {
      // محاولة الإرسال لجدول الإعلانات
      await _supabase.from('announcements').insert({
        'title': title,
        'message': message,
        'type': type == 'announcement' ? 'admin_broadcast' : type,
        'is_read': false,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      
      // إرسال نسخة لجدول الإشعارات العام (إذا كان متاحاً) لضمان التنبيه
      try {
        await _supabase.from('notifications').insert({
          'user_id': null, // null means global for all
          'title': type == 'announcement' 
              ? '📢 إعلان جديد: $title' 
              : (type == 'lesson' ? '📚 درس جديد: $title' : '✨ مكافأة جديدة: $title'),
          'content': message,
          'type': type,
          'is_read': false,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      } catch (e) {
        debugPrint('⚠️ Optional notifications table fallback: $e');
      }
    } catch (e) {
      debugPrint('❌ Error sending announcement: $e');
      rethrow;
    }
  }
}
