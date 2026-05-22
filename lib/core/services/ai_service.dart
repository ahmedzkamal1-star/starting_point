import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiService {
  static final _supabase = Supabase.instance.client;

  /// [V2 AI Core] نداء دالة Gemini الأساسية
  static Future<String> askGemini(String prompt) async {
    try {
      final response = await _supabase.functions.invoke(
        'gemini-ai',
        body: {'prompt': prompt},
      );

      if (response.status == 200) {
        final data = response.data;
        if (data is Map) {
          return data['response']?.toString() ?? "عذراً، لم أستطع الحصول على رد حالياً.";
        }
        return data?.toString() ?? "عذراً، لم أستطع الحصول على رد حالياً.";
      } else {
        return "عذراً، حدث خطأ في التواصل مع خادم الذكاء الاصطناعي (Status: ${response.status})";
      }
    } catch (e) {
      return "عذراً، حدث خطأ تقني: $e";
    }
  }

  /// [Backward Compatibility] وظيفة قديمة كانت تستخدمها لوحة الأدمن
  static Future<String> getResponse(String prompt) async => await askGemini(prompt);

  /// توليد ملخص ذكي لمحتوى الدرس
  static Future<String> generateSummary(String content) async {
    final prompt = "أنت معلم خبير، قم بتلخيص المحتوى التالي في نقاط واضحة ومنظمة بلهجة عربية فصحى بسيطة وودودة: \n\n $content";
    return await askGemini(prompt);
  }

  /// تحليل الفيديو وتقديم المساعدة الذكية بناءً على سياق الكورس
  static Future<String> analyzeVideo({
    required String videoId, 
    required String command,
    String? courseTitle,
    String? videoTitle,
    String? videoUrl,
  }) async {
    final context = """
سياق المحتوى الحالي:
- الكورس: ${courseTitle ?? 'غير محدد'}
- الدرس: ${videoTitle ?? 'غير محدد'}
- الرابط: ${videoUrl ?? 'محتوى داخلي آمن'}

طلب الطالب: $command
""";

    final prompt = "أنت مساعد ذكي مدمج في منصة One Pixel التعليمية. \n$context\n"
        "بناءً على هذا السياق، قدم إجابة احترافية ومفيدة للطالب باللغة العربية. "
        "إذا طلب التلخيص، كن موجزاً ومركزاً على النقاط التعليمية. "
        "إذا طلب ريلز، استخرج جمل قصيرة ملهمة من السياق.";
        
    return await askGemini(prompt);
  }

  /// توليد اختبار قصير (Quiz) بناءً على المحتوى
  static Future<List<Map<String, dynamic>>> generateQuiz(String content) async {
    final prompt = "أنت خبير تقييم تربوي. بناءً على المحتوى التالي، قم بتوليد 3 أسئلة اختيار من متعدد (MCQ) مع 4 خيارات لكل سؤال وتحديد الإجابة الصحيحة. "
        "يجب أن يكون الرد بتنسيق JSON فقط كقائمة من الكائنات (List of Objects) بهذا الشكل: "
        '[{"question": "...", "options": ["a", "b", "c", "d"], "answer": "..."}]'
        "\n\n المحتوى: $content";

    final response = await askGemini(prompt);
    
    try {
      String cleanResponse = response.replaceAll('```json', '').replaceAll('```', '').trim();
      final List<dynamic> decoded = jsonDecode(cleanResponse);
      return List<Map<String, dynamic>>.from(decoded);
    } catch (e) {
      print('❌ Quiz Parsing Error: $e');
      return [];
    }
  }
}
