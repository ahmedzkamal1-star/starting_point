import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../auth/providers/auth_provider.dart';
import '../../courses/models/course_model.dart';
import '../course_details_screen.dart';
import '../services/course_service.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

/// [V2 Providers]
final wishlistCoursesProvider = StreamProvider.autoDispose.family<List<CourseModel>, List<String>>((ref, ids) {
  final service = ref.watch(courseServiceProvider);
  return service.watchWishlist(ids);
});

class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userModelProvider).valueOrNull;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final List<String> wishlistIds = List<String>.from(user?.wishlist ?? []);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildAppBar(context, isDark),
            if (wishlistIds.isEmpty)
              SliverFillRemaining(child: _buildEmptyState(isDark))
            else
              _buildWishlistItems(context, ref, wishlistIds, isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, bool isDark) {
    return SliverAppBar(
      expandedHeight: 100,
      pinned: true,
      backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
      foregroundColor: isDark ? Colors.white : Colors.black87,
      elevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: isDark ? Colors.white : Colors.black87, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        title: Text('المفضلة ♥️', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: isDark ? Colors.white : Colors.black87)),
        centerTitle: true,
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.favorite_border_rounded, size: 80, color: Colors.red.withValues(alpha: 0.2)),
          ),
          const SizedBox(height: 24),
          const Text('قائمة المفضلة فارغة حالياً! 🏜️', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('أضف الكورسات التي تنوي دراستها لاحقاً هنا.', style: TextStyle(color: Colors.grey)),
        ],
      ).animate().fadeIn().scale(delay: 200.ms),
    );
  }

  Widget _buildWishlistItems(BuildContext context, WidgetRef ref, List<String> ids, bool isDark) {
    final idsSubset = ids.take(20).toList();
    final wishlistAsync = ref.watch(wishlistCoursesProvider(idsSubset));
    
    return wishlistAsync.when(
      loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
      error: (e, _) => SliverFillRemaining(child: Center(child: Text('حدث خطأ: $e'))),
      data: (courses) {
        if (courses.isEmpty) return SliverFillRemaining(child: _buildEmptyState(isDark));
        
        return SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final course = courses[index];
                return _buildWishlistCard(context, ref, course, isDark)
                    .animate().fadeIn(delay: (index * 80).ms).slideX(begin: 0.05, end: 0);
              },
              childCount: courses.length,
            ),
          ),
        );
      },
    );
  }

  Widget _buildWishlistCard(BuildContext context, WidgetRef ref, CourseModel course, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.surfaceDark : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: isDark ? Border.all(color: Colors.white.withValues(alpha: 0.08)) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.03),
            blurRadius: 15,
            offset: const Offset(0, 8),
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => Navigator.push(context, AppTransitions.slideZoomRoute(CourseDetailsScreen(course: course))),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _buildCourseImage(course),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              course.title,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.favorite, color: Colors.red, size: 20),
                            onPressed: () => _removeFromWishlist(context, ref, course.id),
                          ),
                        ],
                      ),
                      Text(
                        course.teacherName ?? 'مدرس المادة',
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Icons.star_rounded, color: Colors.amber.shade600, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            course.averageRating.toStringAsFixed(1),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          const Spacer(),
                          Text(
                            course.isFree ? 'مجاني' : '${course.price} ج.م',
                            style: const TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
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
    );
  }

  Widget _buildCourseImage(CourseModel course) {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 5)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: course.coverImageUrl != null
            ? CachedNetworkImage(
                imageUrl: course.coverImageUrl!,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: Colors.grey.shade100),
              )
            : Container(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                child: const Icon(Icons.school_rounded, color: AppTheme.primaryColor, size: 40),
              ),
      ),
    );
  }

  Future<void> _removeFromWishlist(BuildContext context, WidgetRef ref, String courseId) async {
    final user = ref.read(userModelProvider).valueOrNull;
    if (user == null) return;

    try {
      // ✅ [SECURITY] استخدام RPC لضمان عدم حدوث Race Condition وتعديل المصفوفة بأمان
      await Supabase.instance.client.rpc('remove_from_wishlist', params: {
        'p_user_id': user.uid,
        'p_course_id': courseId,
      });
      
      if (context.mounted) {
        showSuccessSnackBar(context, 'تمت الإزالة من المفضلة 🗑️');
      }
    } catch (e) {
      if (context.mounted) {
        showErrorSnackBar(context, 'حدث خطأ أثناء الإزالة: $e');
      }
    }
  }
}
