import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'paymob_service.dart';

// 🏛️ Financial Repository: المركز الرئيسي للعمليات المالية السيادية
class FinancialRepository {
  final _supabase = Supabase.instance.client;

  // 🛡️ Atomic Approval: تحديث الرصيد + السجل + حالة الطلب في نبضة واحدة
  Future<void> processRecharge({
    required String requestId,
    required String userId,
    required double amount,
    required bool approve,
  }) async {
    if (amount <= 0) throw "مبلغ غير صالح";
    
    await _supabase.rpc('process_recharge_v1', params: {
      'p_request_id': requestId,
      'p_user_id': userId,
      'p_amount': amount,
      'p_action': approve ? 'approve' : 'reject'
    });

    // 💰 N&N: تنبيه البوت المالي
    if (approve) {
      try {
        await _supabase.functions.invoke('financial-telegram-bot', body: {
          'type': 'balance_recharge',
          'student_name': userId,
          'amount': amount,
          'method': 'موافقة يدوية',
        });
      } catch (_) {}
    }
  }

  // 📊 Teacher Earnings Aggregation
  Future<double> getTeacherTotalEarnings(String teacherId) async {
    final res = await _supabase.rpc('get_teacher_total_earnings', params: {'p_teacher_id': teacherId});
    return (res as num?)?.toDouble() ?? 0.0;
  }
}

// 🏷️ Coupon Repository: إدارة كوبونات الخصم
class CouponRepository {
  final _supabase = Supabase.instance.client;

  Stream<List<Map<String, dynamic>>> getCouponsStream() {
    return _supabase.from('coupons').stream(primaryKey: ['id']).handleError((e) {
      // Logic for stream recovery can be added here
    });
  }

  Future<void> toggleCouponStatus(String id, bool isActive) async {
    await _supabase.from('coupons').update({'is_active': isActive}).eq('id', id);
  }

  Future<void> createCoupon({
    required String code,
    required double value,
    required String type,
    DateTime? expiry,
  }) async {
    if (code.isEmpty) throw "الكود مطلوب";
    if (value <= 0) throw "القيمة يجب أن تكون أكبر من صفر";

    await _supabase.from('coupons').insert({
      'code': code.toUpperCase().trim(),
      'value': value,
      'type': type,
      'is_active': true,
      'expiry_date': expiry?.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteCoupon(String id) async {
    await _supabase.from('coupons').delete().eq('id', id);
  }
}

// 💳 Payment Repository: إدارة بوابات الدفع عبر Edge Functions الآمنة
class PaymentRepository {
  final PaymobService _paymob = PaymobService();

  /// استدعاء السيرفر الآمن لإنشاء عملية دفع
  Future<Map<String, dynamic>?> processSecurePayment({
    required double amount,
    required String courseId,
    required String userId,
    String? courseName,
    required String email,
    required String name,
    required String phone,
    required bool isWallet,
    required bool isFawry,
  }) async {
    return await _paymob.processPayment(
      amount: amount,
      courseId: courseId,
      userId: userId,
      courseName: courseName,
      userEmail: email,
      userName: name,
      userPhone: phone,
      isWallet: isWallet,
      isFawry: isFawry,
    );
  }
}

// 👛 Wallet Repository: إدارة المحفظة الشخصية للطالب
class WalletRepository {
  final _supabase = Supabase.instance.client;

  Stream<List<Map<String, dynamic>>> getTransactionsStream(String userId) {
    return _supabase.from('transactions')
        .stream(primaryKey: ['id'])
        .handleError((e) => debugPrint("Wallet Stream Error: $e"));
  }

  Future<double> getBalance(String userId) async {
    final res = await _supabase.from('profiles').select('balance').eq('id', userId).single();
    return (res['balance'] as num?)?.toDouble() ?? 0.0;
  }

  Future<Map<String, dynamic>> redeemChargeCode(String code, String userId) async {
    final result = await _supabase.rpc('redeem_charge_code', params: {
      'p_code': code.toUpperCase().trim(),
      'p_user_id': userId
    });
    final data = result as Map<String, dynamic>;

    // 🎟️ N&N: تنبيه البوت المالي عند شحن كوبون ناجح
    if (data['success'] == true) {
      try {
        await _supabase.functions.invoke('financial-telegram-bot', body: {
          'type': 'coupon_redeemed',
          'student_name': userId,
          'code': code,
          'amount': data['amount'],
        });
      } catch (_) {}
    }
    return data;
  }
}

// 👤 User Admin Repository: إدارة شؤون المستخدمين والتحليلات الإدارية
class UserAdminRepository {
  final _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> getUserProfile(String uid) async {
    return await _supabase.from('profiles').select().eq('id', uid).single();
  }

  Future<int> getViolationsCount(String uid) async {
    final res = await _supabase.from('violations').select('id').eq('user_id', uid);
    return res.length;
  }

  Future<int> getTeacherCoursesCount(String uid) async {
    final res = await _supabase.from('courses').select('id').eq('teacher_id', uid);
    return res.length;
  }

  Future<double> getTeacherTotalEarnings(String uid) async {
    final res = await _supabase.rpc('get_teacher_total_earnings', params: {'p_teacher_id': uid});
    return (res as num?)?.toDouble() ?? 0.0;
  }

  Future<void> updateFreezeStatus(String uid, bool isFrozen) async {
    await _supabase.from('profiles').update({'is_frozen': isFrozen}).eq('id', uid);
  }

  Future<void> clearDevices(String uid) async {
    await _supabase.from('profiles').update({'devices': []}).eq('id', uid);
  }

  Future<void> deleteUserAccount(String uid) async {
    await _supabase.from('profiles').delete().eq('id', uid);
  }
}
