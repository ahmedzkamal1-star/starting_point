import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

final paymobServiceProvider = Provider((ref) => PaymobService());

/// 🚀 Elite Secure Paymob Service
/// جميع العمليات الحساسة والمفاتيح السرية تمت إزالتها من هنا بالكامل.
/// هذا الملف هو مجرد واجهة تتصل بـ Supabase Edge Functions.
class PaymobService {
  final _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>?> processPayment({
    required double amount,
    required String courseId,
    required String userId,
    String? courseName,
    required String userEmail,
    required String userName,
    required String userPhone,
    bool isWallet = false,
    bool isFawry = false,
  }) async {
    try {
      String method = 'card';
      if (isFawry) method = 'fawry';
      else if (isWallet) method = 'wallet';

      debugPrint('🚀 Requesting Payment Securely via Edge Functions...');
      
      // استدعاء السيرفر الآمن وتمرير البيانات فقط
      final response = await _supabase.functions.invoke(
        'create-paymob-intention',
        body: {
          'amount': amount,
          'courseId': courseId,
          'userId': userId,
          'userName': userName,
          'userEmail': userEmail,
          'userPhone': userPhone,
          'method': method,
        },
      );

      if (response.status != 200) {
        debugPrint('❌ Secure Backend Error: ${response.data}');
        return null;
      }

      // السيرفر هيرجعلك اللينك أو كود فوري على الجاهز!
      // مثال: { "url": "https://...", "refCode": "9988776655" }
      return response.data as Map<String, dynamic>;
    } catch (e) {
      debugPrint('❌ Secure Paymob Exception: $e');
      return null;
    }
  }

  // دالة إضافية للتحقق من حالة الدفع
  Future<bool> verifyPaymentStatus(int orderId) async {
    try {
      final response = await _supabase.functions.invoke(
        'verify-payment-status',
        body: {'orderId': orderId},
      );
      return response.data['success'] == true;
    } catch (e) {
      return false;
    }
  }
}
