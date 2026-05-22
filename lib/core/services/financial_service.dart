import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class FinancialService {
  static final SupabaseClient _db = Supabase.instance.client;

  /// حساب تقسيم الأرباح بين المدرس والمنصة
  /// يعود بـ {platformFee: 0.0, teacherNet: 0.0}
  static Future<Map<String, double>> calculateSplit(double amount) async {
    try {
      final doc = await _db.from('settings').select().eq('id', 'general').maybeSingle();
      final data = doc?['data'] as Map<String, dynamic>?;
      final feePercent = (data?['platformFeePercent'] ?? 10.0).toDouble();
      
      double platformFee = amount * (feePercent / 100);
      double teacherNet = amount - platformFee;
      
      return {
        'platformFee': platformFee,
        'teacherNet': teacherNet,
      };
    } catch (e) {
      debugPrint('Error calculating financial split: $e');
      // Fallback to 10% if fetching fails
      double platformFee = amount * 0.1;
      return {
        'platformFee': platformFee,
        'teacherNet': amount - platformFee,
      };
    }
  }

  /// تحديث رصيد المستخدم وتسجيل المعاملة باستخدام SQL RPC لضمان الاستقرار المطلق
  static Future<void> updateUserBalance({
    required String userId,
    required double amount,
    required String type, // 'recharge', 'payout'
    required String description,
    String? teacherId,
    String? teacherName,
    String? requestId, // Required for payout
  }) async {
    try {
      if (type == 'recharge') {
        // ✅ [SECURITY] Atomic Recharge via RPC to prevent balance race conditions
        await _db.rpc('atomic_recharge_v1', params: {
          'p_user_id': userId,
          'p_amount': amount,
          'p_description': description,
          'p_admin_id': _db.auth.currentUser?.id,
          'p_admin_name': 'إدارة النظام',
        });
      } else if (type == 'payout' && requestId != null) {
        // استخدام دالة SQL للموافقة على السحب
        await _db.rpc('process_withdrawal_v1', params: {
          'p_request_id': requestId,
          'p_teacher_id': userId,
          'p_amount': amount < 0 ? -amount : amount,
        });
      } else {
        // ✅ [SECURITY] Even fallbacks should use atomic increment if possible
        // For other types, we still use atomic increments for balance
        await _db.rpc('atomic_recharge_v1', params: {
          'p_user_id': userId,
          'p_amount': amount,
          'p_description': description,
          'p_admin_id': teacherId ?? _db.auth.currentUser?.id,
          'p_admin_name': teacherName ?? 'مدرس',
        });
      }
    } catch (e) {
      debugPrint('Critical Financial Error: $e');
      throw Exception('فشل التحديث المالي الآمن: $e');
    }
  }

  /// [V2 Architecture] شحن كود شحن رصيد (Atomic)
  static Future<Map<String, dynamic>> redeemCode({required String userId, required String code}) async {
    try {
      final result = await _db.rpc('redeem_charge_code', params: {
        'p_code': code, 
        'p_user_id': userId
      });
      
      if (result is Map) {
        return {
          'success': result['success'] == true,
          'amount': result['amount'],
          'message': result['message'] ?? (result['success'] == true ? 'تم الشحن بنجاح' : 'الكود غير صالح')
        };
      }
      return {'success': false, 'message': 'استجابة غير متوقعة من السيرفر'};
    } catch (e) {
      return {'success': false, 'message': 'حدث خطأ أثناء الشحن: $e'};
    }
  }

  /// [V2 Architecture] إرسال طلب شحن يدوي عبر إيصال
  static Future<void> submitRechargeRequest({
    required String userId,
    required String userName,
    required double amount,
    required String receiptUrl,
    String? transactionId,
  }) async {
    await _db.from('recharge_requests').insert({
      'user_id': userId,
      'user_name': userName,
      'amount': amount,
      'status': 'pending',
      'receipt_url': receiptUrl,
      if (transactionId != null) 'transaction_id': transactionId,
    });
  }

  /// [V2 Architecture] جلب تيار المعاملات المالية للمستخدم
  static Stream<List<Map<String, dynamic>>> watchTransactions(String userId) {
    return _db
        .from('transactions')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('timestamp', ascending: false);
  }

  /// [V2 Architecture] شراء مكافأة (وسام/إطار/كوبون) بشكل ذري
  static Future<Map<String, dynamic>> purchaseReward({
    required String userId,
    required String rewardId,
    required String rewardType, // 'badge', 'frame', 'coupon'
    required int cost,
    required String description,
  }) async {
    try {
      final result = await _db.rpc('process_reward_purchase_v1', params: {
        'p_user_id': userId,
        'p_reward_id': rewardId,
        'p_reward_type': rewardType,
        'p_cost': cost,
        'p_description': description,
      });

      if (result is Map) {
        return {
          'success': result['success'] == true,
          'message': result['message'] ?? 'فشلت العملية',
          'points_left': result['points_left'],
        };
      }
      return {'success': false, 'message': 'استجابة غير متوقعة من السيرفر'};
    } catch (e) {
      return {'success': false, 'message': 'خطأ في عملية الشراء: $e'};
    }
  }

  /// [V2 Architecture] جلب سجل النقاط
  static Stream<List<Map<String, dynamic>>> watchPointsLog(String userId) {
    return _db
        .from('points_log')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false);
  }

  /// [V2 Architecture] جلب الكوبونات المتاحة
  static Stream<List<Map<String, dynamic>>> watchAvailableCoupons() {
    return _db
        .from('coupons')
        .stream(primaryKey: ['id'])
        .eq('is_active', true)
        .map((list) => list.where((item) => item['point_cost'] != null).toList());
  }
}
