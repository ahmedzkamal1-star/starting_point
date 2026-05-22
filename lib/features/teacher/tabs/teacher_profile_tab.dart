import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/app_design_components.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import 'package:one_pixel/features/auth/login_screen.dart';
import 'package:one_pixel/features/teacher/screens/teacher_edit_profile_screen.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import 'package:one_pixel/core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';

class TeacherProfileTab extends ConsumerWidget {
  const TeacherProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userModelProvider);

    return Directionality(
      textDirection: ui.TextDirection.rtl,
      child: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text('خطأ: $e')),
        data: (user) {
          if (user == null) return const Center(child: Text('لا توجد بيانات'));

          return Scaffold(
            backgroundColor: context.bgColor,
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                _buildAppBar(context, user),
                SliverPadding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildStatsGrid(context),
                      const SizedBox(height: AppSpacing.xl),
                      
                      _buildSectionHeader(context, 'معلومات الحساب 📋'),
                      const SizedBox(height: AppSpacing.md),
                      _buildInfoCard(context, user),
                      
                      const SizedBox(height: AppSpacing.xl),
                      _buildSectionHeader(context, 'إدارة المنصة 🛠️'),
                      const SizedBox(height: AppSpacing.md),
                      _buildActionList(context, ref, user),
                      
                      const SizedBox(height: AppSpacing.xl),
                      AppButton(
                        label: 'تسجيل الخروج',
                        variant: AppButtonVariant.outline,
                        icon: Icons.logout_rounded,
                        onTap: () => _handleLogout(context, ref),
                      ),
                      const SizedBox(height: 120),
                    ]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, UserModel user) {
    return SliverAppBar(
      expandedHeight: 240,
      pinned: true,
      elevation: 0,
      backgroundColor: context.bgColor.withValues(alpha: 0.95),
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        background: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 40),
            Hero(
              tag: 'teacher_profile_avatar',
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary),
                child: CircleAvatar(
                  radius: 45,
                  backgroundColor: context.surfaceColor,
                  backgroundImage: (user.photoUrl != null && user.photoUrl!.isNotEmpty) ? NetworkImage(user.photoUrl!) : null,
                  child: (user.photoUrl == null || user.photoUrl!.isEmpty) ? const Icon(Icons.person, size: 45) : null,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(user.name, style: context.h2),
            Text(user.specialization ?? 'معلم نخبوي', style: context.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _statCard(context, '1.2k', 'الطلاب', Icons.people_rounded, Colors.blue)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: _statCard(context, '4.9', 'التقييم', Icons.star_rounded, Colors.amber)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: _statCard(context, '12', 'الكورسات', Icons.play_lesson_rounded, Colors.purple)),
      ],
    );
  }

  Widget _statCard(BuildContext context, String value, String label, IconData icon, Color color) {
    return AppSurfaceCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(value, style: context.titleMedium.copyWith(fontWeight: FontWeight.bold)),
          Text(label, style: context.labelSmall.copyWith(color: context.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context, UserModel user) {
    return AppSurfaceCard(
      child: Column(
        children: [
          _infoRow(context, Icons.email_outlined, 'البريد الإلكتروني', user.email ?? ''),
          const Divider(height: 24),
          _infoRow(context, Icons.phone_android_outlined, 'رقم الهاتف', user.phone ?? ''),
        ],
      ),
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.textSecondary),
        const SizedBox(width: 12),
        Text(label, style: context.bodyMedium),
        const Spacer(),
        Text(value, style: context.labelSmall.copyWith(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildActionList(BuildContext context, WidgetRef ref, UserModel user) {
    final isDark = context.isDarkMode;
    return AppSurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          AppListTile(
            title: 'تعديل البيانات الشخصية',
            subtitle: 'تحديث الاسم، التخصص، والنبذة',
            icon: Icons.edit_note_rounded,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TeacherEditProfileScreen(user: user))),
          ),
          AppListTile(
            title: isDark ? 'الوضع المضيء' : 'الوضع المظلم',
            subtitle: 'تبديل مظهر المنصة',
            icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            onTap: () => ref.read(themeProvider.notifier).toggleTheme(),
          ),
          AppListTile(
            title: 'أمان الحساب',
            subtitle: 'إدارة الأجهزة والحماية',
            icon: Icons.security_rounded,
            onTap: () => showInfoSnackBar(context, 'ركن الأمان قيد التطوير 🛡️'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(title, style: context.titleLarge);
  }

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    final ok = await PremiumDialogs.showAction(context, 'تسجيل الخروج', 'هل أنت متأكد من رغبتك في تسجيل الخروج؟');
    if (ok == true) {
      await ref.read(authControllerProvider.notifier).logout();
      if (context.mounted) {
        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
      }
    }
  }
}
