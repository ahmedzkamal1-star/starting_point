import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/features/courses/models/course_model.dart';
import 'package:one_pixel/features/student/course_details_screen.dart';
import 'package:one_pixel/features/chat/community_chat_tab.dart';
import 'package:one_pixel/core/utils/route_transitions.dart';

class TeacherProfileScreen extends StatelessWidget {
  final Map<String, dynamic> teacherData;
  const TeacherProfileScreen({super.key, required this.teacherData});

  @override
  Widget build(BuildContext context) {
    final bool isHidden = teacherData['is_profile_hidden'] ?? false;
    final String teacherId = teacherData['id'];

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.bgColor,
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            _buildAppBar(context, isHidden),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isHidden) ...[
                      _buildSectionTitle(context, 'لمحة عن المعلم 👨‍🏫'),
                      const SizedBox(height: AppSpacing.md),
                      _buildBioCard(context),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    _buildSectionTitle(context, 'كورسات المعلم 📚'),
                    const SizedBox(height: AppSpacing.md),
                    _buildTeacherCourses(context, teacherId),
                  ],
                ),
              ),
            ),
          ],
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: SizedBox(
            height: 48, // تصغير الارتفاع قليلاً
            child: AppButton(
              label: 'تواصل مع المعلم',
              icon: Icons.chat_bubble_rounded,
              isFullWidth: false,
              onTap: () => CommunityChatTab.openPrivateChat(
                context,
                teacherId,
                teacherData['name'] ?? 'معلم',
                teacherData['photo_url'],
              ),
            ),
          ),
        ).animate().scale(delay: 500.ms, curve: Curves.easeOutBack),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, bool isHidden) {
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      elevation: 0,
      backgroundColor: context.bgColor.withValues(alpha: 0.95),
      surfaceTintColor: Colors.transparent,
      leading: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: AppSurfaceCard(
          padding: EdgeInsets.zero,
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back_rounded, size: 20),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [context.bgColor, AppColors.primary.withValues(alpha: 0.1)],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Hero(
                tag: 'teacher_avatar_${teacherData['id']}',
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary),
                  child: CircleAvatar(
                    radius: 50,
                    backgroundColor: context.surfaceColor,
                    backgroundImage: teacherData['photo_url'] != null ? CachedNetworkImageProvider(teacherData['photo_url']) : null,
                    child: teacherData['photo_url'] == null ? const Icon(Icons.person, size: 50) : null,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(teacherData['name'] ?? 'معلم نخبوي', style: context.h2),
              if (!isHidden && teacherData['specialization'] != null) ...[
                const SizedBox(height: 4),
                Text(teacherData['specialization'], style: context.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(title, style: context.titleLarge);
  }

  Widget _buildBioCard(BuildContext context) {
    final String bio = teacherData['bio'] ?? 'لا يوجد وصف متاح حالياً لهذا المعلم.';
    return AppSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 16),
              const SizedBox(width: 8),
              Text('نبذة تعريفية', style: context.labelSmall.copyWith(color: context.textSecondary)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(bio, style: context.bodyMedium.copyWith(height: 1.6)),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms);
  }

  Widget _buildTeacherCourses(BuildContext context, String teacherId) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: Supabase.instance.client.from('courses').select().eq('teacher_id', teacherId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.isEmpty) return _buildEmptyCourses();

        // تطبيق نفس فلاتر الخصوصية والأرشفة المستخدمة في باقي التطبيق
        final courses = snapshot.data!.where((doc) => 
          doc['is_archived'] != true && 
          doc['is_published'] != false && 
          doc['is_private'] != true
        ).toList();
        
        if (courses.isEmpty) return _buildEmptyCourses();

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: courses.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            childAspectRatio: 0.75,
          ),
          itemBuilder: (context, index) {
            final course = CourseModel.fromMap(courses[index], courses[index]['id'].toString());
            return _buildSmallCourseCard(context, course);
          },
        );
      },
    );
  }

  Widget _buildSmallCourseCard(BuildContext context, CourseModel course) {
    return AppSurfaceCard(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.push(context, AppTransitions.fadeScaleRoute(CourseDetailsScreen(course: course))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
              child: CachedNetworkImage(
                imageUrl: course.coverImageUrl ?? '',
                width: double.infinity,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Container(color: AppColors.primarySoft, child: const Icon(Icons.school)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title, style: context.bodyMedium.copyWith(fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(course.subject, style: context.caption),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 100.ms);
  }

  Widget _buildEmptyCourses() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            Icon(Icons.video_library_outlined, size: 48, color: AppColors.primary.withValues(alpha: 0.2)),
            const SizedBox(height: AppSpacing.md),
            const Text('لا توجد كورسات متاحة حالياً', style: TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
