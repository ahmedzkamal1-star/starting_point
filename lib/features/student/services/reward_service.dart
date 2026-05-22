import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class RewardService {
  final _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>?> checkDailyLogin(String userId) async {
    try {
      // 1. استدعاء الدالة الآمنة من قاعدة البيانات
      // الدالة دي هترجعلي بيانات المكافأة أو هتقولي إنه أخدها قبل كده النهاردة
      final response = await _supabase.rpc(
        'claim_daily_reward',
        params: {'p_student_id': userId},
      );

      final result = response as Map<String, dynamic>;

      if (result['success'] == true) {
        // تم استلام المكافأة بنجاح
        return {
          'points_added': result['points_earned'],
          'consecutive_days': result['current_streak'],
          'message': result['message'],
          'is_milestone': (result['current_streak'] % 7 == 0) || (result['current_streak'] % 30 == 0),
        };
      } else {
        // رسالة: تم استلام المكافأة اليوم بالفعل، أو خطأ آخر
        debugPrint('Reward Info: ${result['message']}');
        return null;
      }
      
    } on PostgrestException catch (e) {
      debugPrint('❌ Secure Reward Database Error: ${e.message}');
      return null;
    } catch (e) {
      debugPrint('❌ Secure Reward Exception: $e');
      return null;
    }
  }
}
