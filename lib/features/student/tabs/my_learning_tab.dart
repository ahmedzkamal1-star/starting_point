import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/models/user_model.dart';
import '../services/course_service.dart';
import '../../courses/models/course_model.dart';
import '../course_details_screen.dart';
import '../screens/all_courses_screen.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';

// ═══════════════════════════════════════════════════════════════
//  MyLearningTab - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class MyLearningTab extends ConsumerWidget {
  const MyLearningTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
            child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // Optimized Static Background (V2 Performance Budget)
            Container(color: isDark ? const Color(0xFF0F0F0F) : const Color(0xFFF1F5F9)),
            if (isDark)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topLeft,
                      radius: 1.5,
                      colors: [AppTheme.primaryColor.withValues(alpha: 0.05), Colors.transparent],
                    ),
                  ),
                ),
              ),

            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildPremiumAppBar(context, isDark, user),
                _buildSearchBar(context, isDark),
                if (user == null || user.enrolledCourses.isEmpty)
                  SliverFillRemaining(child: _buildEmptyState(isDark))
                else
                  _buildEnrolledCoursesList(context, user, isDark, ref),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: InkWell(
          onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(AllCoursesScreen())),
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05)),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, 10)),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, color: AppTheme.primaryColor),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'ابحث عن أي كورس في المنصة... 🔍',
                    style: TextStyle(color: isDark ? Colors.white54 : Colors.grey.shade600, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                  child: const Text('استكشف', style: TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumAppBar(BuildContext context, bool isDark, UserModel? user) {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
        background: ClipRRect(
          borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(50), bottomRight: Radius.circular(50)),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark 
                  ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                  : [AppTheme.primaryColor, AppTheme.primaryColor.withBlue(180)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                Positioned(top: -50, right: -30, child: CircleAvatar(radius: 100, backgroundColor: Colors.white.withValues(alpha: 0.03))),
                Positioned(bottom: -30, left: -20, child: CircleAvatar(radius: 60, backgroundColor: Colors.white.withValues(alpha: 0.02))),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 40),
                      const Text(
                        'رحلتي التعليمية 🎓',
                        style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1.0),
                      ).animate().fadeIn(duration: 600.ms).moveY(begin: 20, end: 0),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: Text(
                          'لديك ${user?.enrolledCourses.length ?? 0} كورس نشط حالياً',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                      ).animate().fadeIn(delay: 200.ms).moveY(begin: 10, end: 0),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_stories_rounded, size: 80, color: Colors.grey.withValues(alpha: 0.2)),
          const SizedBox(height: 24),
          const Text('لم تبدأ رحلتك بعد! 📚', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('استكشف الكورسات المتاحة وابدأ الآن', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ).animate().fadeIn().scale(delay: 200.ms),
    );
  }

  Widget _buildEnrolledCoursesList(BuildContext context, UserModel user, bool isDark, WidgetRef ref) {
    final enrolledCoursesAsync = ref.watch(enrolledCoursesProvider);

    return enrolledCoursesAsync.when(
      loading: () => const SliverToBoxAdapter(child: Center(child: Padding(
        padding: EdgeInsets.all(40),
        child: CircularProgressIndicator(),
      ))),
      error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('حدث خطأ أثناء تحميل الكورسات: $e'))),
      data: (courses) {
        if (courses.isEmpty) return SliverFillRemaining(child: _buildEmptyState(isDark));
        
        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 160),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildPremiumCourseTile(context, user, courses[index], isDark, index),
              childCount: courses.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildPremiumCourseTile(BuildContext context, UserModel user, CourseModel course, bool isDark, int index) {
    final totalLessons = course.totalLessons;
    final completedCount = course.weeks.expand((w) => w.items).where((item) => user.completedItems.contains(item.id)).length;
    final double progress = totalLessons > 0 ? (completedCount / totalLessons).clamp(0.0, 1.0) : 0.0;
    final String heroTag = 'mylearning_cover_${course.id}';

    return Semantics(
      label: 'كورس: ${course.title}. التقدم: ${(progress * 100).toInt()} بالمائة',
      button: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.push(context, AppTransitions.slideZoomRoute(CourseDetailsScreen(course: course, heroTag: heroTag)));
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  _buildImage(course, heroTag),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(course.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: -0.5, height: 1.1), maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(course.subject, style: TextStyle(color: isDark ? Colors.white38 : Colors.grey.shade600, fontSize: 13, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 20),
                        _buildProgress(progress, isDark),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                              child: Text('$completedCount/$totalLessons مكتمل', style: const TextStyle(color: AppTheme.primaryColor, fontSize: 11, fontWeight: FontWeight.w900)),
                            ),
                            Text('${(progress * 100).toInt()}%', style: TextStyle(color: isDark ? Colors.white60 : Colors.black87, fontSize: 13, fontWeight: FontWeight.w900)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).animate().fadeIn(delay: (index * 80).ms).moveX(begin: 10, end: 0);
  }

  Widget _buildImage(CourseModel course, String heroTag) {
    return Container(
      width: 85, height: 85,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Hero(
          tag: heroTag,
          child: (course.coverImageUrl != null && course.coverImageUrl!.isNotEmpty)
              ? CachedNetworkImage(
                  imageUrl: course.coverImageUrl!,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => AppAnimations.skeletonCard(height: 85, width: 85),
                )
              : Container(color: AppTheme.primaryColor.withValues(alpha: 0.1), child: const Icon(Icons.play_lesson_rounded, color: AppTheme.primaryColor)),
        ),
      ),
    );
  }

  Widget _buildProgress(double progress, bool isDark) {
    return Stack(
      children: [
        Container(height: 7, width: double.infinity, decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.grey.shade100, borderRadius: BorderRadius.circular(10))),
        FractionallySizedBox(
          widthFactor: progress,
          child: Container(
            height: 7,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFFF59E0B)]),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 5)],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(
      top: top, right: right, left: left, bottom: bottom, 
      child: Container(
        width: size, 
        height: size, 
        decoration: BoxDecoration(
          shape: BoxShape.circle, 
          boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)]
        )
      ).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-30, -30), end: const Offset(30, 30), duration: duration, curve: Curves.easeInOutSine)
    );
  }

  // Using CourseService for enrolled courses to ensure correct stream behavior
}

final enrolledCoursesProvider = FutureProvider.autoDispose<List<CourseModel>>((ref) async {
  final user = ref.watch(userModelProvider).valueOrNull;
  if (user == null || user.enrolledCourses.isEmpty) return [];
  
  final service = ref.watch(courseServiceProvider);
  return await service.getEnrolledCourses(user.enrolledCourses);
});
