import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../courses/models/course_model.dart';
import 'package:one_pixel/core/services/cache_service.dart';

class CourseService {
  final _supabase = Supabase.instance.client;
  static const String allCoursesCacheKey = 'v2_all_courses_cache';

  /// [V2 Architecture] جلب تيار من الكورسات مع دعم الكاش الذكي
  Stream<List<CourseModel>> watchAllCourses() {
    return _supabase
        .from('courses')
        .stream(primaryKey: ['id'])
        .order('created_at')
        .map((docs) {
          // حفظ البيانات في الكاش عند كل تحديث ناجح من السيرفر
          AppCacheService.saveData(allCoursesCacheKey, docs);
          
          return docs
              .where((doc) => doc['is_archived'] != true && doc['is_published'] != false && doc['is_private'] != true)
              .map((doc) => CourseModel.fromMap(doc, doc['id'].toString()))
              .toList();
        });
  }

  /// [V2 Architecture] جلب الكورسات من الكاش كحل احتياطي سريع
  List<CourseModel> getCachedCourses() {
    final cachedData = AppCacheService.getData(allCoursesCacheKey);
    if (cachedData == null) return [];
    
    final docs = List<Map<String, dynamic>>.from(cachedData);
    return docs
        .where((doc) => doc['is_archived'] != true && doc['is_published'] != false && doc['is_private'] != true)
        .map((doc) => CourseModel.fromMap(doc, doc['id'].toString()))
        .toList();
  }
  /// [V2 Architecture] جلب الكورسات المشترك بها الطالب حالياً بشكل مباشر
  Future<List<CourseModel>> getEnrolledCourses(List<String> courseIds) async {
    final validIds = courseIds.where((id) => id.trim().isNotEmpty).toList();
    if (validIds.isEmpty) return [];
    
    try {
      final response = await _supabase
          .from('courses')
          .select()
          .inFilter('id', validIds);
          
      final docs = List<Map<String, dynamic>>.from(response);
      
      // ✅ الحماية ضد فشل التحليل (Parsing): إذا فشل كورس واحد، لا تدمر القائمة كلها
      final List<CourseModel> validCourses = [];
      for (var doc in docs) {
        try {
          validCourses.add(CourseModel.fromMap(doc, doc['id'].toString()));
        } catch (parseError) {
          debugPrint('⚠️ Error parsing enrolled course ${doc['id']}: $parseError');
        }
      }
      
      return validCourses;
    } catch (e) {
      debugPrint('❌ Error fetching enrolled courses: $e');
      return [];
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
}

final courseServiceProvider = Provider<CourseService>((ref) => CourseService());

// المزود الأساسي للكورسات (Stream)
final allCoursesStreamProvider = StreamProvider.autoDispose<List<CourseModel>>((ref) {
  final service = ref.watch(courseServiceProvider);
  return service.watchAllCourses();
});

// إدارة حالة الفلاتر بشكل منفصل لتقليل الـ Rebuilds
class CourseFilters {
  final String searchQuery;
  final String selectedStage;
  final String selectedSubject;
  final String priceFilter;
  final List<String> selectedTargetNodeIds; // ✅ فلتر شجرة التصنيف
  final int? ageFilter; // ✅ فلتر العمر

  CourseFilters({
    this.searchQuery = '',
    this.selectedStage = 'الكل',
    this.selectedSubject = 'الكل',
    this.priceFilter = 'الكل',
    this.selectedTargetNodeIds = const [],
    this.ageFilter,
  });

  bool get hasAdvancedFilters => selectedTargetNodeIds.isNotEmpty || ageFilter != null;

  CourseFilters copyWith({
    String? searchQuery,
    String? selectedStage,
    String? selectedSubject,
    String? priceFilter,
    List<String>? selectedTargetNodeIds,
    int? ageFilter,
    bool clearAge = false,
  }) {
    return CourseFilters(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedStage: selectedStage ?? this.selectedStage,
      selectedSubject: selectedSubject ?? this.selectedSubject,
      priceFilter: priceFilter ?? this.priceFilter,
      selectedTargetNodeIds: selectedTargetNodeIds ?? this.selectedTargetNodeIds,
      ageFilter: clearAge ? null : (ageFilter ?? this.ageFilter),
    );
  }
}

final courseFiltersProvider = StateProvider<CourseFilters>((ref) => CourseFilters());

// مزود الكورسات المفلترة (محسوب)
final filteredCoursesProvider = Provider.autoDispose<List<CourseModel>>((ref) {
  final coursesAsync = ref.watch(allCoursesStreamProvider);
  final filters = ref.watch(courseFiltersProvider);
  
  // إذا كانت البيانات محملة، قم بفلترتها
  return coursesAsync.maybeWhen(
    data: (courses) => _filterCourses(courses, filters),
    orElse: () {
      // إذا لم تكن محملة، حاول جلب الكاش أولاً لتجنب الشاشة البيضاء
      final cached = ref.read(courseServiceProvider).getCachedCourses();
      return _filterCourses(cached, filters);
    },
  );
});

List<CourseModel> _filterCourses(List<CourseModel> courses, CourseFilters filters) {
  final query = filters.searchQuery.toLowerCase().trim();
  
  return courses.where((course) {
    final matchesQuery = query.isEmpty || 
        course.title.toLowerCase().contains(query) || 
        course.subject.toLowerCase().contains(query) || 
        course.teacherName.toLowerCase().contains(query);
        
    final matchesStage = filters.selectedStage == 'الكل' || course.stage == filters.selectedStage;
    final matchesSubject = filters.selectedSubject == 'الكل' || course.subject.toLowerCase() == filters.selectedSubject.toLowerCase();
    final matchesPrice = filters.priceFilter == 'الكل' || (filters.priceFilter == 'مجاني' ? course.isFree : !course.isFree);
    
    // ✅ فلتر التصنيف الشجري: يتحقق من وجود تقاطع بين تصنيفات الكورس والفلتر المختار
    final matchesTargeting = filters.selectedTargetNodeIds.isEmpty ||
        course.targetNodeIds.any((id) => filters.selectedTargetNodeIds.contains(id));

    // ✅ فلتر العمر: يتحقق أن عمر الطالب يقع ضمن نطاق الكورس المستهدف
    bool matchesAge = true;
    if (filters.ageFilter != null) {
      final age = filters.ageFilter!;
      if (course.targetAgeMin != null && age < course.targetAgeMin!) matchesAge = false;
      if (course.targetAgeMax != null && age > course.targetAgeMax!) matchesAge = false;
    }
    
    return matchesQuery && matchesStage && matchesSubject && matchesPrice && matchesTargeting && matchesAge;
  }).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
