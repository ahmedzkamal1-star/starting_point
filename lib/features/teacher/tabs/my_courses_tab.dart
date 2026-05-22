import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import '../../admin/screens/admin_add_course_screen.dart';
import '../../admin/screens/course_sales_details_screen.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import '../../courses/models/course_model.dart';

// ═══════════════════════════════════════════════════════════════
//  MyCoursesTab - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class MyCoursesTab extends StatelessWidget {
  const MyCoursesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final teacherUid = Supabase.instance.client.auth.currentUser?.id;

    if (teacherUid == null) return _buildAuthRequired(isDark);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        body: Stack(
          children: [
            // Background Decorative Blobs
            _buildBlob(top: -100, right: -100, size: 500, color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.1 : 0.05)),
            _buildBlob(bottom: 100, left: -100, size: 400, color: Colors.blue.withValues(alpha: isDark ? 0.08 : 0.03)),
            
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: Supabase.instance.client.from('courses').stream(primaryKey: ['id']).eq('teacher_id', teacherUid),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
                final courses = snap.data!;
                
                return Center(
                  child: SizedBox(
                    width: MediaQuery.of(context).size.width > 1100 ? 1000 : MediaQuery.of(context).size.width,
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        _buildSliverAppBar(context, isDark),
                        if (courses.isEmpty)
                          SliverFillRemaining(child: _buildEmpty(isDark, context))
                        else ...[
                          SliverToBoxAdapter(child: _buildStatsGlass(courses, isDark)),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 160),
                            sliver: SliverGrid(
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 4 : (MediaQuery.of(context).size.width > 800 ? 3 : 2),
                                crossAxisSpacing: 18,
                                mainAxisSpacing: 18,
                                childAspectRatio: MediaQuery.of(context).size.width > 800 ? 0.85 : 0.75,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (_, i) => _PremiumTeacherCourseCard(data: courses[i], isDark: isDark, index: i),
                                childCount: courses.length,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context, bool isDark) {
    return SliverAppBar(
      expandedHeight: 140,
      collapsedHeight: 80,
      pinned: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        centerTitle: false,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'مكتبة كورساتي 🎥',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : Colors.black87,
                letterSpacing: -0.5
              ),
            ),
            InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAddCourseScreen())),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF6366F1)]),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3))],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text('إضافة كورس', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ),
          ],
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppTheme.primaryColor.withValues(alpha: isDark ? 0.15 : 0.05),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }



  Widget _buildStatsGlass(List<Map<String, dynamic>> courses, bool isDark) {
    final totalStudents = courses.fold<int>(0, (s, d) => s + ((d['enrolled_count'] ?? 0) as int));
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [const Color(0xFF1E293B).withValues(alpha: 0.9), const Color(0xFF0F172A).withValues(alpha: 0.9)]
            : [Colors.white, const Color(0xFFF1F5F9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05), blurRadius: 30, offset: const Offset(0, 10))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StatItem(val: '${courses.length}', label: 'كورس', color: AppTheme.primaryColor, icon: Icons.layers_rounded),
              _StatItem(val: '$totalStudents', label: 'طالب', color: Colors.greenAccent, icon: Icons.people_rounded),
              _StatItem(val: '4.9', label: 'تقييم', color: Colors.amber, icon: Icons.star_rounded),
            ],
          ),
        ),
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }

  Widget _buildEmpty(bool isDark, BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppTheme.primaryColor.withValues(alpha: 0.1), blurRadius: 40, spreadRadius: 10)],
              ),
              child: Icon(Icons.video_collection_rounded, size: 80, color: AppTheme.primaryColor.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 40),
            const Text(
              'أطلق إبداعك التعليمي! 🎬',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(
              'لا توجد كورسات حالياً. ابدأ برفع أول محتوى لك واجذب انتباه آلاف الطلاب المتحمسين للتعلم.',
              textAlign: TextAlign.center,
              style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, height: 1.7, fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminAddCourseScreen())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('إنشاء كورس جديد الآن'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                elevation: 0
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().scale(delay: 200.ms, curve: Curves.easeOutBack);
  }

  Widget _buildAuthRequired(bool isDark) {
    return const Center(child: Text('يرجى تسجيل الدخول للوصول إلى مكتبتك 🔐', style: TextStyle(fontWeight: FontWeight.bold)));
  }

  Widget _buildBlob({double? top, double? right, double? left, double? bottom, required double size, required Color color}) {
    return Positioned(top: top, right: right, left: left, bottom: bottom, child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color, boxShadow: [BoxShadow(color: color, blurRadius: 100, spreadRadius: 50)]))).animate(onPlay: (c) => c.repeat(reverse: true)).move(begin: const Offset(-20, -20), end: const Offset(20, 20), duration: 10.seconds);
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.val, required this.label, required this.color, required this.icon});
  final String val, label; final Color color; final IconData icon;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 10),
        Text(val, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.w900)),
      ],
    );
  }
}

class _PremiumTeacherCourseCard extends StatelessWidget {
  const _PremiumTeacherCourseCard({required this.data, required this.isDark, required this.index});
  final Map<String, dynamic> data; final bool isDark; final int index;

  @override
  Widget build(BuildContext context) {
    final String? imageUrl = data['cover_image_url']?.toString();
    final bool hasValidImage = imageUrl != null && imageUrl.isNotEmpty && imageUrl.startsWith('http');

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          )
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminAddCourseScreen(courseToEdit: CourseModel.fromMap(data, data['id'].toString())))),
        child: Column(
          children: [
            Expanded(
              flex: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  hasValidImage 
                    ? CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.cover) 
                    : Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppTheme.primaryColor.withValues(alpha: 0.2), AppTheme.primaryColor.withValues(alpha: 0.05)],
                          ),
                        ),
                        child: Icon(Icons.video_collection_rounded, color: AppTheme.primaryColor.withValues(alpha: 0.4), size: 40),
                      ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.edit_rounded, color: Colors.white, size: 14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      data['title'] ?? 'كورس غير معنون', 
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, height: 1.3), 
                      maxLines: 2, 
                      overflow: TextOverflow.ellipsis
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _smallInfo(Icons.people_alt_rounded, '${data['enrolled_count'] ?? 0} طالب'),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CourseSalesDetailsScreen(course: CourseModel.fromMap(data, data['id'].toString()), isTeacherView: true))),
                          child: Container(
                            padding: const EdgeInsets.all(8), 
                            decoration: BoxDecoration(color: Colors.teal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), 
                            child: const Icon(Icons.bar_chart_rounded, color: Colors.teal, size: 16)
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 80).ms).scale(begin: const Offset(0.9, 0.9), curve: Curves.easeOutCubic);
  }

  Widget _smallInfo(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.grey),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
