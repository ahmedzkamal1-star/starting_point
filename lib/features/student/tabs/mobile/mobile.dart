import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import 'package:one_pixel/features/courses/models/course_model.dart';
import 'package:one_pixel/features/student/course_details_screen.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/core/widgets/announcement_banner.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import 'package:one_pixel/features/student/screens/all_courses_screen.dart';
import 'package:one_pixel/features/student/screens/teacher_profile_screen.dart';
import 'package:one_pixel/core/services/cache_service.dart';
import 'package:one_pixel/features/student/screens/smart_notification_screen.dart';
import 'package:one_pixel/features/student/screens/student_categories_screen.dart';
import 'package:one_pixel/features/student/tabs/my_learning_tab.dart'; // ✅ للوصول لـ enrolledCoursesProvider

// ✅ Data provider with Offline Fallback
final lastAccessedCourseProvider = FutureProvider<CourseModel?>((ref) async {
  final user = ref.watch(userModelProvider).valueOrNull;
  if (user == null || user.enrolledCourses.isEmpty) return null;
  
  const cacheKey = 'last_accessed_course';
  
  try {
    final data = await Supabase.instance.client
        .from('courses')
        .select()
        .inFilter('id', user.enrolledCourses)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
        
    if (data != null) {
      await AppCacheService.saveData(cacheKey, data);
      return CourseModel.fromMap(data, data['id'].toString());
    }
  } catch (e) {
    debugPrint('Offline Fallback active for lastAccessedCourse');
  }

  // Fallback to cache
  final cached = AppCacheService.getData(cacheKey);
  if (cached != null) return CourseModel.fromMap(cached, cached['id'].toString());
  
  return null;
});

class StudentHomeMobile extends ConsumerWidget {
  const StudentHomeMobile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userModelProvider);

    return userAsync.when(
      data: (user) => _buildContent(context, user, ref),
      loading: () => _buildLoadingState(context),
      error: (e, _) => _buildErrorState(context, e.toString(), ref),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 60),
            AppAnimations.skeletonCard(height: 30, width: 200),
            const SizedBox(height: 30),
            AppAnimations.skeletonCard(height: 100),
            const SizedBox(height: 30),
            AppAnimations.skeletonCard(height: 25, width: 150),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: AppAnimations.skeletonCard(height: 120)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: AppAnimations.skeletonCard(height: 120)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off_rounded, size: 64, color: AppColors.danger.withValues(alpha: 0.5)),
              const SizedBox(height: AppSpacing.lg),
              Text('حدث خطأ في الاتصال', style: context.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text('سنقوم بعرض البيانات المحفوظة محلياً إن وجدت.', style: context.bodySmall, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'إعادة المحاولة',
                isFullWidth: false,
                onTap: () => ref.invalidate(userModelProvider),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, UserModel? user, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.bgColor,
        body: Stack(
          children: [
            // Animated Premium Gradient Background
            const Positioned.fill(child: AnimatedAmbientBackground()),
            
            // Cinematic Background Blobs (reduced opacity for cleaner hierarchy)
            _buildAnimatedBlob(top: -100, right: -150, size: 500, color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.05 : 0.02), duration: 20.seconds),
            _buildAnimatedBlob(bottom: 200, left: -100, size: 400, color: Colors.blueAccent.withValues(alpha: isDark ? 0.04 : 0.02), duration: 25.seconds),

            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildHeader(context, user, ref),
                
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                    child: AnnouncementBanner(),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate(
                      AppAnimations.staggeredList([
                        _buildQuickStats(context, user),
                        const SizedBox(height: AppSpacing.md),
                        // Student Categories Button
                        ElevatedButton.icon(
                          onPressed: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const StudentCategoriesScreen())),
                          icon: const Icon(Icons.category_rounded),
                          label: const Text('عرض التصنيفات', style: TextStyle(fontWeight: FontWeight.w900)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 45),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                                                // Student Lessons Button
                        ElevatedButton.icon(
                          onPressed: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const AllCoursesScreen())),
                          icon: const Icon(Icons.menu_book_rounded),
                          label: const Text('عرض الدروس', style: TextStyle(fontWeight: FontWeight.w900)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 45),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _buildMotivationCard(isDark),
                        const SizedBox(height: AppSpacing.md),
                        if (user != null) DailyRewardBanner(userId: user.uid),
                        const SizedBox(height: AppSpacing.xl),
                        
                        AppSectionHeader(
                          title: 'دوراتي التعليمية 📖',
                          actionLabel: 'عرض الكل',
                          onActionTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const MyLearningTab())),
                        ),
                        _buildEnrolledCoursesHorizontal(context, ref, isDark),
                        const SizedBox(height: AppSpacing.xl),

                        AppSectionHeader(
                          title: 'كورسات المنصة 🌐',
                          actionLabel: 'عرض الكل',
                          onActionTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const AllCoursesScreen())),
                        ),
                        _buildPlatformCourses(context),
                        const SizedBox(height: AppSpacing.xl),

                        const AppSectionHeader(title: 'نخبة المعلمين 👨‍🏫'),
                        _buildEliteTeachers(context),
                        const SizedBox(height: AppSpacing.xl),

                        if (user?.year != null) ...[
                          AppSectionHeader(
                            title: 'مقترح لمستواك 🎯',
                            actionLabel: 'الكل',
                            onActionTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const AllCoursesScreen())),
                          ),
                          _buildRecommendedCourses(context, user!),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                      
                      const SizedBox(height: 100),
                      ]),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'صباح الخير 🌅';
    if (hour >= 12 && hour < 18) return 'يومك سعيد ☀️';
    return 'مساء الخير 🌙';
  }

  Widget _buildHeader(BuildContext context, UserModel? user, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SliverAppBar(
      expandedHeight: 150,
      pinned: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        background: ClipRRect(
          borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(40), bottomRight: Radius.circular(40)),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark 
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [AppTheme.primaryColor, AppTheme.primaryColor.withBlue(200)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              children: [
                // 🔹 العلامة المائية لشعار One Pixel (شفافية مخففة جداً لعدم التشتيت)
                Align(
                  alignment: Alignment.center,
                  child: Opacity(
                    opacity: 0.02,
                    child: Transform.translate(
                      offset: const Offset(0, 10),
                      child: Image.asset('assets/images/logo.png', width: 140, height: 140),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        _buildUserAvatar(user, isDark),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_getGreeting(), style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                              Text(user?.name ?? 'طالبنا العزيز', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, height: 1.2)),
                              if (user?.year != null)
                                Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                                  child: Text('السنة ${user!.year}', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                                ),
                            ],
                          ),
                        ),
                        _buildSearchIcon(context, isDark),
                        const SizedBox(width: 8),
                        _buildThemeToggle(context, ref, isDark),
                        const SizedBox(width: 8),
                        _buildNotificationIcon(context, isDark),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeToggle(BuildContext context, WidgetRef ref, bool isDark) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        ref.read(themeProvider.notifier).toggleTheme();
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
        child: Icon(
          isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }

  Widget _buildSearchIcon(BuildContext context, bool isDark) {
    return GestureDetector(
      onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const AllCoursesScreen())),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
        child: const Icon(Icons.search_rounded, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildNotificationIcon(BuildContext context, bool isDark) {
    return GestureDetector(
      onTap: () => Navigator.push(context, AppTransitions.slideUpRoute(const SmartNotificationScreen())),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), shape: BoxShape.circle),
        child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildQuickStats(BuildContext context, UserModel? user) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.6) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.primaryColor.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statColumn(Icons.stars_rounded, '${user?.totalPoints ?? 0}', 'نقطة', Colors.amber),
          _verticalDivider(isDark),
          _statColumn(Icons.local_fire_department_rounded, '${user?.streak ?? 0}', 'أيام 🔥', Colors.orange),
          _verticalDivider(isDark),
          _statColumn(Icons.account_balance_wallet_rounded, '${user?.balance ?? 0}', 'ج.م', Colors.green),
        ],
      ),
    );
  }

  Widget _verticalDivider(bool isDark) {
    return Container(
      height: 25,
      width: 1,
      color: isDark ? Colors.white10 : Colors.black12,
    );
  }

  Widget _statColumn(IconData icon, String value, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 16)
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, height: 1.1)),
            Text(label, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 10, height: 1.1, fontWeight: FontWeight.bold)),
          ],
        ),
      ],
    );
  }

  Widget _buildEnrolledCoursesHorizontal(BuildContext context, WidgetRef ref, bool isDark) {
    final coursesAsync = ref.watch(enrolledCoursesProvider);
    return coursesAsync.when(
      data: (courses) {
        if (courses.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: courses.length,
            itemBuilder: (context, index) {
              final course = courses[index];
              return Container(
                width: 240,
                margin: const EdgeInsets.only(left: 16),
                child: AppSurfaceCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(context, AppTransitions.fadeScaleRoute(CourseDetailsScreen(course: course)));
                  },
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: CachedNetworkImage(
                          imageUrl: course.coverImageUrl ?? course.imageUrl,
                          width: 80, height: 80, fit: BoxFit.cover,
                          placeholder: (context, url) => AppAnimations.skeletonCard(height: 80, width: 80),
                        )
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(course.title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: isDark ? Colors.white : Colors.black87), maxLines: 2, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 8),
                            Text('متابعة التعلم 🚀', style: TextStyle(color: AppTheme.primaryColor, fontSize: 10, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => SizedBox(height: 140, child: ListView.builder(scrollDirection: Axis.horizontal, itemCount: 3, itemBuilder: (_, __) => Padding(padding: const EdgeInsets.only(left: 16), child: AppAnimations.skeletonCard(height: 140, width: 240)))),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildPlatformCourses(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('courses').stream(primaryKey: ['id']).eq('is_published', true).order('created_at', ascending: false).limit(5),
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];
        if (data.isEmpty && snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(height: 200, child: ListView.builder(scrollDirection: Axis.horizontal, itemCount: 3, itemBuilder: (_, __) => Padding(padding: const EdgeInsets.only(left: 16), child: AppAnimations.skeletonCard(height: 200, width: 160))));
        }
        if (data.isEmpty) return const SizedBox.shrink();

        return SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: data.length,
            itemBuilder: (context, index) {
              final c = CourseModel.fromMap(data[index], data[index]['id'].toString());
              return Container(
                width: 160,
                margin: const EdgeInsets.only(left: 16),
                child: AppSurfaceCard(
                  padding: EdgeInsets.zero,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(context, AppTransitions.fadeScaleRoute(CourseDetailsScreen(course: c)));
                  },
                  child: Column(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                          child: CachedNetworkImage(
                            imageUrl: c.coverImageUrl ?? c.imageUrl,
                            width: double.infinity, fit: BoxFit.cover,
                            placeholder: (context, url) => AppAnimations.skeletonCard(),
                          )
                        )
                      ),
                      Padding(padding: const EdgeInsets.all(12), child: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildEliteTeachers(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('profiles').stream(primaryKey: ['id']).eq('role', 'teacher').limit(8),
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];
        if (data.isEmpty && snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(
            height: 100, 
            child: ListView.builder(
              scrollDirection: Axis.horizontal, 
              itemCount: 5, 
              itemBuilder: (_, __) => Padding(
                padding: const EdgeInsets.only(left: 16), 
                child: AppAnimations.skeletonCard(height: 60, width: 60, shape: BoxShape.circle)
              )
            )
          );
        }
        return SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: data.length,
            itemBuilder: (context, index) {
              final t = data[index];
              return Padding(
                padding: const EdgeInsets.only(left: 16),
                child: GestureDetector(
                  onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(TeacherProfileScreen(teacherData: t))),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 30, 
                        backgroundImage: t['photo_url'] != null ? CachedNetworkImageProvider(t['photo_url']) : null, 
                        child: t['photo_url'] == null ? const Icon(Icons.person) : null
                      ),
                      const SizedBox(height: 8),
                      Text(t['name'] ?? 'مدرس', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildDiscoverAllCard(BuildContext context, bool isDark) {
    return AppSurfaceCard(
      color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.15 : 0.08),
      onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(const AllCoursesScreen())),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.primaryColor, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.explore_rounded, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('استكشف جميع كورسات المنصة 🧭', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppTheme.primaryColor)),
                Text('ابحث عن أي مادة أو مدرس واشترك الآن', style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.primaryColor),
        ],
      ),
    );
  }

  Widget _buildRecommendedCourses(BuildContext context, UserModel user) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('courses').stream(primaryKey: ['id']).eq('year', user.year ?? '').limit(6),
      builder: (context, snapshot) {
        final data = snapshot.data ?? [];
        if (data.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            alignment: Alignment.center,
            child: Column(
              children: [
                Icon(Icons.auto_awesome_motion_rounded, color: Colors.grey.withValues(alpha: 0.3), size: 48),
                const SizedBox(height: 12),
                const Text('لا توجد كورسات مقترحة لهذا المستوى حالياً', style: TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          );
        }

        return GridView.builder(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 16, crossAxisSpacing: 16, childAspectRatio: 0.8),
          itemCount: data.length,
          itemBuilder: (context, index) {
            final c = CourseModel.fromMap(data[index], data[index]['id'].toString());
            return AppSurfaceCard(
              padding: EdgeInsets.zero,
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.push(context, AppTransitions.fadeScaleRoute(CourseDetailsScreen(course: c)));
              },
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                      child: Hero(
                        tag: 'course_image_${c.id}',
                        child: CachedNetworkImage(
                          imageUrl: c.coverImageUrl ?? c.imageUrl,
                          width: double.infinity, fit: BoxFit.cover,
                          placeholder: (context, url) => AppAnimations.skeletonCard(),
                        ),
                      )
                    )
                  ),
                  Padding(padding: const EdgeInsets.all(12), child: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis)),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUserAvatar(UserModel? user, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 2),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: CircleAvatar(
        radius: 28,
        backgroundColor: Colors.white.withValues(alpha: 0.1),
        backgroundImage: (user?.photoUrl != null && user!.photoUrl!.isNotEmpty) 
          ? CachedNetworkImageProvider(user.photoUrl!) 
          : null,
        child: (user?.photoUrl == null || user!.photoUrl!.isEmpty) 
          ? const Icon(Icons.person_rounded, color: Colors.white, size: 28) 
          : null,
      ),
    );
  }
  Widget _buildMotivationCard(bool isDark) {
    final tips = [
      'الاستمرارية هي مفتاح النجاح. ذاكر ولو 15 دقيقة يومياً!',
      'التنظيم يوفر نصف الوقت. رتب جدولك اليومي.',
      'لا تؤجل عمل اليوم إلى الغد. ابدأ الآن!',
      'الفهم العميق خير من الحفظ السريع. ركز في التفاصيل.',
      'صحتك النفسية مهمة. خذ فترات راحة قصيرة.',
    ];
    final tip = tips[DateTime.now().day % tips.length];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
              ? [AppTheme.primaryColor.withValues(alpha: 0.1), const Color(0xFF0F172A)]
              : [AppTheme.primaryColor.withValues(alpha: 0.05), Colors.white],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: isDark ? Colors.white10 : AppTheme.primaryColor.withValues(alpha: 0.1)),
        boxShadow: [
          if (!isDark) BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.05), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.1),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: Colors.amber.withValues(alpha: 0.2), blurRadius: 15, spreadRadius: -5)
              ]
            ),
            child: const Icon(Icons.lightbulb_rounded, color: Colors.amber, size: 32),
          ),
          const SizedBox(height: 16),
          const Text(
            'نصيحة اليوم ✨', 
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5)
          ),
          const SizedBox(height: 8),
          Text(
            tip, 
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14, 
              color: isDark ? const Color(0xFFD1D5DB) : Colors.black87,
              height: 1.5,
              fontWeight: FontWeight.bold
            )
          ),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(0.95, 0.95));
  }


  Widget _buildAnimatedBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color, required Duration duration}) {
    return Positioned(
      top: top, right: right, left: left, bottom: bottom, 
      child: Container(
        width: size, height: size, 
        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)])
      ).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-30, -30), end: const Offset(30, 30), duration: duration, curve: Curves.easeInOutSine)
    );
  }
}

class DailyRewardBanner extends StatefulWidget {
  final String userId;
  const DailyRewardBanner({super.key, required this.userId});
  @override
  State<DailyRewardBanner> createState() => _DailyRewardBannerState();
}

class _DailyRewardBannerState extends State<DailyRewardBanner> {
  bool _isClaimed = false;
  @override
  void initState() {
    super.initState();
    final lastClaim = AppCacheService.getData('daily_reward_${widget.userId}');
    if (lastClaim != null) {
      final claimDate = DateTime.parse(lastClaim.toString());
      final now = DateTime.now();
      if (claimDate.year == now.year && claimDate.month == now.month && claimDate.day == now.day) setState(() => _isClaimed = true);
    }
  }
  @override
  Widget build(BuildContext context) {
    if (_isClaimed) return const SizedBox.shrink();
    return AppSurfaceCard(
      color: Colors.amber.withValues(alpha: 0.1),
      child: Row(
        children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Colors.amber, Colors.orange]), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.card_giftcard_rounded, color: Colors.white)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('الهدية اليومية 🎁', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)), const Text('احصل على 10 نقاط لتسجيل دخولك اليوم!', style: TextStyle(fontSize: 11))])),
      ElevatedButton(
        onPressed: () async {
          try {
            final supabase = Supabase.instance.client;
            
            // 1. جلب النقاط الحالية لضمان الزيادة الصحيحة
            final userDoc = await supabase
                .from('profiles')
                .select('points, total_points')
                .eq('id', widget.userId)
                .single();
                
            final int currentPoints = (userDoc['points'] ?? 0) as int;
            final int currentTotalPoints = (userDoc['total_points'] ?? currentPoints) as int;
            
            // 2. تحديث جدول البيانات
            await supabase.from('profiles').update({
              'points': currentPoints + 10,
              'total_points': currentTotalPoints + 10,
              'last_login_at': DateTime.now().toUtc().toIso8601String(),
            }).eq('id', widget.userId);
            
            // 3. محاولة تسجيل العملية في سجل النقاط (اختياري)
            try {
              await supabase.from('points_log').insert({
                'user_id': widget.userId,
                'amount': 10,
                'description': 'هدية تسجيل الدخول اليومي 🎁',
                'created_at': DateTime.now().toUtc().toIso8601String(),
              });
            } catch (_) {}

            AppCacheService.saveData('daily_reward_${widget.userId}', DateTime.now().toIso8601String());
            
            if (mounted) {
              setState(() => _isClaimed = true);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('🎉 مبروك! حصلت على 10 نقاط.'),
                  backgroundColor: Colors.green,
                )
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('حدث خطأ: $e'), 
                  backgroundColor: Colors.red
                )
              );
            }
          }
        }, 
        style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.white), 
        child: const Text('استلام')
      ),
        ],
      ),
    );
  }
}

class AnimatedAmbientBackground extends StatefulWidget {
  const AnimatedAmbientBackground({super.key});

  @override
  State<AnimatedAmbientBackground> createState() => _AnimatedAmbientBackgroundState();
}

class _AnimatedAmbientBackgroundState extends State<AnimatedAmbientBackground> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 15),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Curated premium HSL-tailored colors
    final bgDark1 = const Color(0xFF020617);
    final bgDark2 = const Color(0xFF0F172A);
    final bgLight1 = const Color(0xFFF8FAFC);
    final bgLight2 = const Color(0xFFEEF2F6);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [bgDark1, bgDark2, const Color(0xFF050B18)]
                  : [bgLight1, bgLight2, const Color(0xFFE2E8F0)],
              begin: Alignment(-1.0 + _controller.value * 0.4, -1.0 + _controller.value * 0.4),
              end: Alignment(1.0 - _controller.value * 0.4, 1.0 - _controller.value * 0.4),
            ),
          ),
        );
      },
    );
  }
}
