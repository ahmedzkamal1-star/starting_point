import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import '../models/targeting_node_model.dart';
import '../models/course_model.dart';

class TargetingService {
  final _supabase = Supabase.instance.client;

  /// جلب الشجرة كاملة مرتبة
  Future<List<TargetingNode>> getFullTree() async {
    try {
      final response = await _supabase
          .from('targeting_nodes')
          .select()
          .order('display_order');
      
      return (response as List)
          .map((n) => TargetingNode.fromMap(n, n['id'].toString()))
          .toList();
    } catch (e) {
      debugPrint('Error fetching targeting tree: $e');
      return [];
    }
  }

  /// جلب عقد التصنيف المباشرة حسب الـ parentId (أبناء العقدة)
  Future<List<TargetingNode>> getNodesByParent(String? parentId) async {
    try {
      var query = _supabase
          .from('targeting_nodes')
          .select()
          .eq('is_active', true);
      
      if (parentId == null) {
        query = query.filter('parent_id', 'is', null);
      } else {
        query = query.eq('parent_id', parentId);
      }

      final response = await query.order('display_order');
      return (response as List)
          .map((n) => TargetingNode.fromMap(n, n['id'].toString()))
          .toList();
    } catch (e) {
      debugPrint('Error fetching targeting nodes by parent: $e');
      return [];
    }
  }

  /// جلب تفاصيل مسار العقدة بالكامل (Node Path) لسهولة العرض
  Future<TargetingPath?> getNodePath(String nodeId) async {
    try {
      final response = await _supabase
          .from('targeting_tree')
          .select('path_ids, path_names')
          .eq('id', nodeId)
          .maybeSingle();

      if (response == null) return null;

      final parseList = (dynamic val) => val is List ? List<String>.from(val) : <String>[];
      return TargetingPath(
        nodeIds: parseList(response['path_ids']),
        nodeNames: parseList(response['path_names']),
      );
    } catch (e) {
      debugPrint('Error fetching node path: $e');
      return null;
    }
  }

  /// إضافة عقدة تصنيف جديدة للأدمن
  Future<TargetingNode?> createNode({
    required String name,
    String? nameEn,
    String? parentId,
    required int level,
    int displayOrder = 0,
    int? ageMin,
    int? ageMax,
    String? iconUrl,
    bool isActive = true,
    Map<String, dynamic> metadata = const {},
  }) async {
    try {
      final data = await _supabase.from('targeting_nodes').insert({
        'name': name,
        'name_en': nameEn,
        'parent_id': parentId,
        'level': level,
        'display_order': displayOrder,
        'age_min': ageMin,
        'age_max': ageMax,
        'icon_url': iconUrl,
        'is_active': isActive,
        'metadata': metadata,
      }).select().single();

      return TargetingNode.fromMap(data, data['id'].toString());
    } catch (e) {
      debugPrint('Error creating targeting node: $e');
      return null;
    }
  }

  /// تعديل عقدة تصنيف موجودة
  Future<TargetingNode?> updateNode(String id, Map<String, dynamic> updates) async {
    try {
      final data = await _supabase
          .from('targeting_nodes')
          .update(updates)
          .eq('id', id)
          .select()
          .single();

      return TargetingNode.fromMap(data, data['id'].toString());
    } catch (e) {
      debugPrint('Error updating targeting node: $e');
      return null;
    }
  }

  /// حذف عقدة تصنيف
  Future<bool> deleteNode(String id) async {
    try {
      await _supabase.from('targeting_nodes').delete().eq('id', id);
      return true;
    } catch (e) {
      debugPrint('Error deleting targeting node: $e');
      return false;
    }
  }

  /// جلب الكورسات الموصى بها لطالب بناءً على مساره الأكاديمي وعمره
  Future<List<CourseModel>> getRecommendedCourses(String userId) async {
    try {
      // 1. جلب بيانات ملف الطالب
      final profile = await _supabase
          .from('profiles')
          .select('academic_node_ids, age, center_id')
          .eq('id', userId)
          .maybeSingle();
      
      if (profile == null) return [];

      final parseList = (dynamic val) => val is List ? List<String>.from(val) : <String>[];
      final academicNodeIds = parseList(profile['academic_node_ids']);
      final age = (profile['age'] as num?)?.toInt();
      final centerId = profile['center_id']?.toString();

      // 2. جلب جميع الكورسات المنشورة والنشطة
      var query = _supabase
          .from('courses')
          .select()
          .eq('is_published', true)
          .eq('is_archived', false);

      final response = await query;
      final allCourses = (response as List)
          .map((c) => CourseModel.fromMap(c, c['id'].toString()))
          .toList();

      // 3. التصفية البرمجية للنتائج (Client-side filtering) لضمان مرونة الشروط وتجنب استعلامات SQL المعقدة أو ثغرات الفهارس
      return allCourses.where((course) {
        // أ. التحقق من السنتر إذا كان الكورس مخصصاً لسنتر معين
        final isForCenter = course.toMap()['is_for_center'] ?? false;
        final courseCenterId = course.toMap()['center_id']?.toString();
        if (isForCenter) {
          if (centerId == null || courseCenterId != centerId) {
            return false; // الطالب لا ينتمي لنفس السنتر
          }
        }

        // ب. التحقق من الفئة المستهدفة (إذا لم تكن الكورسات عامة)
        if (course.targetNodeIds.isNotEmpty) {
          // يجب أن يكون هناك تقاطع بين العقد الأكاديمية للطالب والعقد المستهدفة للكورس
          final hasIntersection = course.targetNodeIds.any((nodeId) => academicNodeIds.contains(nodeId));
          if (!hasIntersection) return false;
        }

        // ج. التحقق من تطابق العمر
        if (age != null) {
          if (course.targetAgeMin != null && age < course.targetAgeMin!) return false;
          if (course.targetAgeMax != null && age > course.targetAgeMax!) return false;
        }

        return true;
      }).toList();
    } catch (e) {
      debugPrint('Error getting recommended courses: $e');
      return [];
    }
  }

  /// فلترة الكورسات المتقدمة بناءً على قائمة العقد وعمر معين
  Future<List<CourseModel>> filterCourses({
    List<String>? nodeIds,
    int? age,
    bool? isFree,
    String? searchQuery,
  }) async {
    try {
      var query = _supabase
          .from('courses')
          .select()
          .eq('is_published', true)
          .eq('is_archived', false);

      if (isFree != null) {
        query = query.eq('is_free', isFree);
      }
      
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        query = query.ilike('title', '%$searchQuery%');
      }

      final response = await query;
      final allCourses = (response as List)
          .map((c) => CourseModel.fromMap(c, c['id'].toString()))
          .toList();

      return allCourses.where((course) {
        if (nodeIds != null && nodeIds.isNotEmpty) {
          final hasIntersection = course.targetNodeIds.any((nodeId) => nodeIds.contains(nodeId));
          if (!hasIntersection) return false;
        }

        if (age != null) {
          if (course.targetAgeMin != null && age < course.targetAgeMin!) return false;
          if (course.targetAgeMax != null && age > course.targetAgeMax!) return false;
        }

        return true;
      }).toList();
    } catch (e) {
      debugPrint('Error filtering courses: $e');
      return [];
    }
  }
}
