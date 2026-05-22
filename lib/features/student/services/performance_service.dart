import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PerformanceService {
  final _supabase = Supabase.instance.client;

  /// [V2 Architecture] جلب تقارير الأداء الشاملة للطالب بشكل آمن
  Future<Map<String, dynamic>> fetchPerformanceStats(String userId) async {
    try {
      // 1. بيانات الملف الشخصي والرصيد والكورسات
      final userResponse = await _supabase.from('profiles').select().eq('id', userId).single();
      
      // 2. نتائج الاختبارات وحساب المعدل
      final examsRes = await _supabase.from('quiz_results').select('score, total_questions').eq('student_id', userId);
      final examsData = List<Map<String, dynamic>>.from(examsRes);
      
      double avgPercentage = 0;
      if (examsData.isNotEmpty) {
        double totalPct = 0;
        int validExams = 0;
        
        for (var exam in examsData) {
          final score = (exam['score'] ?? 0) as num;
          final total = (exam['total_questions'] ?? 0) as num;
          
          if (total > 0) {
            totalPct += (score / total) * 100;
            validExams++;
          }
        }
        
        if (validExams > 0) {
          avgPercentage = totalPct / validExams;
        }
      }

      // 3. النشاطات الأخيرة
      final activitiesRes = await _supabase
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(5);
      final activities = List<Map<String, dynamic>>.from(activitiesRes);

      return {
        'courses': (userResponse['enrolled_courses'] as List?)?.length ?? 0,
        'exams': examsData.length,
        'balance': (userResponse['balance'] ?? 0.0).toDouble(),
        'percentage': avgPercentage.toInt(),
        'activities': activities,
      };
    } catch (e) {
      throw 'حدث خطأ أثناء تحميل التقارير: $e';
    }
  }
}

final performanceServiceProvider = Provider<PerformanceService>((ref) => PerformanceService());

final performanceStatsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null) throw 'يرجى تسجيل الدخول أولاً';
  
  final service = ref.watch(performanceServiceProvider);
  return service.fetchPerformanceStats(userId);
});
