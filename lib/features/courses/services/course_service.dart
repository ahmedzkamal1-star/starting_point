import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import '../models/course_model.dart';

class CourseService {
  final _supabase = Supabase.instance.client;

  /// جلب بيانات كورس معين بواسطة المعرف
  Future<CourseModel?> getCourseById(String courseId) async {
    try {
      final data = await _supabase
          .from('courses')
          .select()
          .eq('id', courseId)
          .maybeSingle();
      
      if (data == null) return null;
      return CourseModel.fromMap(data, data['id'].toString());
    } catch (e) {
      debugPrint('Error fetching course by ID: $e');
      return null;
    }
  }

  /// جلب نسبة تقدم الطالب في دورة معينة
  Future<double> getUserProgress(CourseModel course, String userId) async {
    try {
      final userDoc = await _supabase
          .from('profiles')
          .select('completed_items')
          .eq('id', userId)
          .maybeSingle();
      
      final rawItems = userDoc?['completed_items'];
      final completedItems = rawItems is List ? List<String>.from(rawItems) : <String>[];
      final totalItems = course.totalLessons;
      
      if (totalItems == 0) return 0.0;
      
      int completedCount = 0;
      for (var week in course.weeks) {
        for (var item in week.items) {
          if (completedItems.contains('${course.id}_${item.id}')) {
            completedCount++;
          }
        }
      }
      
      return completedCount / totalItems;
    } catch (e) {
      return 0.0;
    }
  }

  /// [DEPRECATED] استخدم addLessonCompletion بدلاً من هذه لضمان الأمان والاتساق
  @Deprecated('استخدم addLessonCompletion لضمان العمليات الذرية عبر السيرفر')
  Future<void> markLessonComplete({
    required String userId,
    required String courseId,
    required String lessonId,
    int pointsToAdd = 5,
    bool isFreeCourse = false,
  }) async {
    // تم تحويل هذا المنطق بالكامل إلى RPC لضمان الأمان
    await addLessonCompletion(userId, courseId, lessonId);
  }

  /// جلب بيانات اختبار معين
  Future<Map<String, dynamic>?> getQuiz(String quizId) async {
    return await _supabase
        .from('quizzes')
        .select()
        .eq('id', quizId)
        .maybeSingle();
  }

  /// حفظ نتيجة الاختبار وتحديث تقدم الطالب
  Future<void> saveQuizResult({
    required String userId,
    required String quizId,
    required String courseId,
    required int score,
    required int totalPoints,
    required double percentage,
    required bool passed,
    required DateTime startTime,
    required int timeSpentSeconds,
    int pointsAwarded = 20,
  }) async {
    // 1. تسجيل المحاولة في الجدول الجديد
    await _supabase.from('quiz_results').insert({
      'student_id': userId,
      'quiz_id': quizId,
      'quiz_title': 'اختبار الدورة', // يمكن تمريره لاحقاً
      'score': score,
      'total_questions': totalPoints,
      'percentage': percentage,
      'passed': passed,
      'time_spent_seconds': timeSpentSeconds,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });

    // 2. إذا نجح، نحدّث بيانات الملف الشخصي بمكافأة حسب الأداء
    if (passed) {
      final completionKey = 'quiz_$quizId'; 
      
      // تحديد النقاط بناءً على النسبة لزيادة التنافسية
      int finalAwardedPoints = 20; // الافتراضي للنجاح
      if (percentage >= 100) {
        finalAwardedPoints = 50; // مكافأة التميز الكامل
      } else if (percentage >= 90) {
        finalAwardedPoints = 30; // مكافأة التفوق
      }

      final userDoc = await _supabase
          .from('profiles')
          .select('completed_items, points, total_points')
          .eq('id', userId)
          .maybeSingle();
      
      if (userDoc == null) return;

      final rawItems = userDoc['completed_items'];
      final List<String> items = rawItems is List ? List<String>.from(rawItems) : [];
      final int currentPoints = (userDoc['points'] ?? 0) as int;

      if (!items.contains(completionKey)) {
        items.add(completionKey);
        await _supabase.from('profiles').update({
          'completed_items': items,
          'points': currentPoints + finalAwardedPoints,
          'total_points': (userDoc['total_points'] ?? currentPoints) + finalAwardedPoints,
        }).eq('id', userId);
      }
    }
  }

  /// إتمام شراء دورة بشكل آمن مع توزيع الأرباح (RPC v4)
  Future<void> purchaseCourse({
    required String userId,
    required String courseId,
    required double price,
    required String teacherId,
    String? discountCode,
  }) async {
    // نستخدم secure_course_purchase_v2 لضمان استقرار العمليات المالية
    await _supabase.rpc('secure_course_purchase_v2', params: {
      'p_user_id': userId,
      'p_course_id': courseId,
      'p_coupon_code': discountCode,
    });
  }

  /// التحقق من كود الخصم (Server-side)
  Future<Map<String, dynamic>?> validateDiscountCode(String code, String courseId, {String? userId}) async {
    final response = await _supabase.rpc('validate_discount_code', params: {
      'p_code': code,
      'p_course_id': courseId,
      'p_user_id': userId,
    });
    return response as Map<String, dynamic>?;
  }

  /// تحديث حالة إكمال درس (بشكل آمن عبر السيرفر)
  Future<void> addLessonCompletion(String userId, String courseId, String itemId) async {
    try {
      // ✅ [SECURITY] Verify enrollment and mark complete atomically on the server
      // يتم حساب النقاط، تحديث الـ Log، والتحقق من إتمام الكورس بالكامل داخل هذا الـ RPC
      await _supabase.rpc('safe_mark_lesson_complete', params: {
        'p_user_id': userId,
        'p_course_id': courseId,
        'p_lesson_id': itemId,
      });
    } catch (e) {
      debugPrint('Error marking completion securely: $e');
    }
  }
  /// [V2 Architecture] جلب كورسات المفضلة للطالب
  Stream<List<CourseModel>> watchWishlist(List<String> wishlistIds) {
    if (wishlistIds.isEmpty) return Stream.value([]);
    
    return _supabase
        .from('courses')
        .stream(primaryKey: ['id'])
        .map((data) => data
            .where((map) => wishlistIds.contains(map['id'].toString()))
            .map((map) => CourseModel.fromMap(map, map['id'].toString()))
            .toList());
  }

  /// [V2 Architecture] إزالة كورس من المفضلة بشكل آمن عبر السيرفر
  Future<void> removeFromWishlist(String userId, List<String> currentWishlist, String courseId) async {
    await _supabase.rpc('remove_from_wishlist', params: {
      'p_user_id': userId,
      'p_course_id': courseId,
    });
  }

  /// [V2 Architecture] إضافة كورس للمفضلة بشكل آمن عبر السيرفر
  Future<void> addToWishlist(String userId, List<String> currentWishlist, String courseId) async {
    await _supabase.rpc('add_to_wishlist', params: {
      'p_user_id': userId,
      'p_course_id': courseId,
    });
  }
}
