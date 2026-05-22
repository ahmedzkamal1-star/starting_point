import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class AdminService {
  final _supabase = Supabase.instance.client;

  /// Records an administrative action for auditing
  Future<void> logAction({
    required String action,
    Map<String, dynamic>? details,
  }) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      // Get admin name from profiles
      final profileRes = await _supabase
          .from('profiles')
          .select('name')
          .eq('id', user.id)
          .maybeSingle();

      await _supabase.from('admin_audit_logs').insert({
        'admin_id': user.id,
        'admin_name': profileRes?['name'] ?? 'Admin',
        'action': action,
        'details': details,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint('❌ Audit Log Error: $e');
    }
  }

  /// Bulk enroll students into a course
  Future<void> bulkEnroll({
    required List<String> studentIds,
    required String courseId,
  }) async {
    try {
      // 1. Get all profiles for these students
      final profiles = await _supabase
          .from('profiles')
          .select('id, enrolled_courses')
          .filter('id', 'in', studentIds);

      // 2. Process each profile to add the courseId if not exists
      for (var profile in profiles) {
        List<String> enrolled = List<String>.from(profile['enrolled_courses'] ?? []);
        if (!enrolled.contains(courseId)) {
          enrolled.add(courseId);
          await _supabase
              .from('profiles')
              .update({'enrolled_courses': enrolled})
              .eq('id', profile['id']);
        }
      }

      // 3. Log the action
      await logAction(
        action: 'تفعيل كورس بالجملة',
        details: {
          'course_id': courseId,
          'student_count': studentIds.length,
          'students': studentIds,
        },
      );
    } catch (e) {
      throw Exception('فشل التفعيل الجماعي: $e');
    }
  }
}
