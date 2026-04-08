import 'package:google_generative_ai/google_generative_ai.dart';
import 'dart:convert';

/// خدمة الذكاء الاصطناعي المبنية على Google Gemini
class AiService {
  // للبيئة الحقيقية يجب تخزين المفتاح في مكان آمن (.env مثلا)
  static const String _apiKey = 'API_KEY_HERE';

  static GenerativeModel get _model {
    return GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: _apiKey,
    );
  }

  /// دالة لتوليد ملخص بأهم النقاط للدرس
  static Future<String> generateSummary(String lessonContent) async {
    // في حالة عدم توفر المفتاح حاليا نقوم بإرجاع نص تجريبي
    if (_apiKey == 'API_KEY_HERE') {
      await Future.delayed(const Duration(seconds: 2));
      return '• هذا ملخص تجريبي، يرجى وضع الـ API Key الحقيقي لتفعيل الميزة.\n• الكورس يناقش أساسيات الفيزياء.\n• تم شرح قانون نيوتن الأول.';
    }

    try {
      final prompt = 'قم بتلخيص محتوى الدرس التالي في هيئة نقاط مختصرة ومفيدة جدا للطالب مستخدما اللغة العربية:\n\n$lessonContent';
      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);
      return response.text ?? 'لم نتمكن من توليد الملخص';
    } catch (e) {
      return 'حدث خطأ أثناء الاتصال بالمساعد الذكي: $e';
    }
  }

  /// دالة لتوليد أسئلة (Quiz) من محتوى الدرس
  static Future<List<Map<String, dynamic>>> generateQuiz(String lessonContent) async {
    if (_apiKey == 'API_KEY_HERE') {
      await Future.delayed(const Duration(seconds: 2));
      return [
        {
          'question': 'ما هو موضوع هذا الدرس (سؤال تجريبي)؟',
          'options': ['فيزياء', 'كيمياء', 'أحياء', 'رياضيات'],
          'correctAnswerIndex': 0,
        },
        {
          'question': 'هل الذكاء الاصطناعي مفيد للطلاب؟',
          'options': ['نعم جدا', 'لا', 'مضيعة للوقت', 'غير متأكد'],
          'correctAnswerIndex': 0,
        }
      ];
    }

    try {
      final prompt = '''
قم بتوليد 3 أسئلة اختيار من متعدد باللغة العربية بناء على محتوى الدرس التالي للإجابة عليها كاختبار للطالب.
أريد الرد في صيغة JSON فقط، بحيث يكون بصيغة قائمة (Array) وكل سؤال بصيغة كائن (Object) يحتوي على خصائص:
- question (السؤال)
- options (قائمة نصية من 4 إجابات)
- correctAnswerIndex (رقم الإجابة الصحيحة من 0 إلى 3)

محتوى الدرس:
$lessonContent
''';
      final content = [Content.text(prompt)];
      final response = await _model.generateContent(content);
      
      String jsonText = response.text ?? '[]';
      // تنظيف النص في حالة أرسل جيسون بداخل علامات ماركداون
      jsonText = jsonText.replaceAll('```json', '').replaceAll('```', '').trim();
      
      final List<dynamic> parsed = jsonDecode(jsonText);
      return parsed.cast<Map<String, dynamic>>();
    } catch (e) {
      print('AI Error: $e');
      return [];
    }
  }
}
