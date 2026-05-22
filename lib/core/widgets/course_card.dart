import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../features/courses/models/course_model.dart';
import '../theme/app_theme.dart';

// ═══════════════════════════════════════════════════════════════
//  CourseCard - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class CourseCard extends StatelessWidget {
  final CourseModel course;
  final VoidCallback onTap;
  final bool? isDark;
  final String? heroTag;

  const CourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.isDark,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(left: 16, bottom: 10),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white),
          boxShadow: [
            BoxShadow(
              color: isDark ? Colors.black45 : Colors.black.withValues(alpha: 0.06),
              blurRadius: 25,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image & Badge
            Stack(
              children: [
                Hero(
                  tag: heroTag ?? 'course_cover_${course.id}',
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                      child: (course.coverImageUrl != null && course.coverImageUrl!.isNotEmpty)
                          ? CachedNetworkImage(
                              imageUrl: course.coverImageUrl!,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                              placeholder: (_, __) => Container(color: isDark ? Colors.white10 : Colors.grey[200]),
                              errorWidget: (_, __, ___) => _buildPlaceholder(),
                            )
                          : _buildPlaceholder(),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFFF59E0B)]),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 8)],
                    ),
                    child: Text(
                      course.isFree || (course.price == null || course.price == 0) ? 'مجاناً ✨' : '${course.price} ج.م',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: AppTheme.primaryColor.withValues(alpha: 0.1), shape: BoxShape.circle),
                        child: const Icon(Icons.person_rounded, size: 10, color: AppTheme.primaryColor),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          course.teacherName ?? 'معلم معتمد',
                          style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _stat(Icons.auto_awesome_motion_rounded, '${course.totalLessons} حصة', Colors.blue),
                      _stat(Icons.star_rounded, course.averageRating.toString(), Colors.amber),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String val, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
      ],
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      height: 170,
      width: double.infinity,
      color: Colors.grey.withValues(alpha: 0.1),
      child: const Icon(Icons.movie_filter_rounded, color: Colors.grey, size: 40),
    );
  }
}
