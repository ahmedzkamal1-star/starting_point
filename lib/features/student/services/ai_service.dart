import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:one_pixel/core/constants/api_constants.dart';

class AIService {
  /// [V2 Architecture] إرسال رسالة للمساعد الذكي مع استراتيجية تراجع أسي (Exponential Backoff)
  Future<String> sendMessage({
    required String userId,
    required String message,
  }) async {
    int retryCount = 0;
    const int maxRetries = 3;
    
    while (retryCount < maxRetries) {
      try {
        final response = await http.post(
          Uri.parse(ApiConstants.aiChatWebhookUrl),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "chatInput": message,
            "user_id": userId, // [SECURITY] يفضل مستقبلاً التحقق من التوكن في الـ Backend
          }),
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          return data['output'] ?? "لم أستطع فهم ذلك، جرب مرة أخرى.";
        } else {
          retryCount++;
          if (retryCount < maxRetries) {
            // استراتيجية تراجع أسي ذكية
            final waitMs = (500 * pow(2, retryCount)).toInt();
            await Future.delayed(Duration(milliseconds: waitMs));
          }
        }
      } catch (e) {
        retryCount++;
        if (retryCount >= maxRetries) {
          throw 'تعذر الاتصال بالمساعد الذكي حالياً. تأكد من اتصالك بالإنترنت.';
        }
        final waitMs = (500 * pow(2, retryCount)).toInt();
        await Future.delayed(Duration(milliseconds: waitMs));
      }
    }
    
    throw 'عذراً، حدث خطأ غير متوقع في الاتصال بالمساعد الذكي.';
  }
}

final aiServiceProvider = Provider<AIService>((ref) => AIService());
