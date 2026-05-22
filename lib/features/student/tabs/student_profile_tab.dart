import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../../core/theme/app_design_system.dart';
import '../../../../core/widgets/app_design_components.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/auth/models/user_model.dart';
import '../screens/student_edit_profile_screen.dart';
import '../screens/security_settings_screen.dart';
import '../screens/support_center_screen.dart';
import '../screens/wallet_screen.dart';
import '../../../../core/providers/theme_provider.dart';
import '../widgets/profile_frame_widget.dart';
import '../../../../core/widgets/premium_dialogs.dart';
import 'package:one_pixel/core/models/user_role.dart';
import '../screens/rewards_shop_screen.dart';
import '../../../../core/services/support_service.dart';
import '../../auth/login_screen.dart';

class StudentProfileTab extends ConsumerStatefulWidget {
  const StudentProfileTab({super.key});

  @override
  ConsumerState<StudentProfileTab> createState() => _StudentProfileTabState();
}

class _StudentProfileTabState extends ConsumerState<StudentProfileTab> {
  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(userModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return userAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('خطأ: $e')),
      data: (user) {
        if (user == null) return const Center(child: Text('لا توجد بيانات'));

        return Directionality(
          textDirection: ui.TextDirection.rtl,
          child: Scaffold(
            backgroundColor: context.bgColor,
            body: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(userModelProvider);
                await ref.read(userModelProvider.future);
              },
              color: AppColors.primary,
              backgroundColor: context.surfaceColor,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics()),
                slivers: [
                  _buildAppBar(context, user),
                  SliverPadding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildStatsRow(context, user),
                        const SizedBox(height: AppSpacing.xl),
        
        
                        const SizedBox(height: AppSpacing.xl),
                        _buildSectionHeader(context, 'الإعدادات والتحكم ⚙️'),
                        const SizedBox(height: AppSpacing.md),
                        _buildSettingsList(context, ref, user, isDark),
        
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
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppBar(BuildContext context, UserModel user) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      stretch: true,
      backgroundColor: context.bgColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.blurBackground,
        ],
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark 
                  ? [const Color(0xFF0F172A), const Color(0xFF1E293B), const Color(0xFF0F172A)]
                  : [const Color(0xFF6366F1).withValues(alpha: 0.15), const Color(0xFFA855F7).withValues(alpha: 0.1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => StudentEditProfileScreen(user: user)),
                ),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706), Color(0xFF6366F1)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(color: const Color(0xFFF59E0B).withValues(alpha: 0.4), blurRadius: 30, spreadRadius: 4),
                    ],
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: context.surfaceColor, shape: BoxShape.circle),
                    child: ProfileFrameWidget(
                      frameType: user.selectedFrame,
                      radius: 64,
                      child: CircleAvatar(
                        radius: 60,
                        backgroundColor: context.surfaceColor,
                        backgroundImage: (user.photoUrl != null && user.photoUrl!.isNotEmpty)
                            ? CachedNetworkImageProvider(user.photoUrl!)
                            : null,
                        child: (user.photoUrl == null || user.photoUrl!.isEmpty)
                            ? Icon(Icons.person_rounded, size: 50, color: AppColors.primary.withValues(alpha: 0.5))
                            : null,
                      ),
                    ),
                  ),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true)).scale(duration: 3.seconds, begin: const Offset(1, 1), end: const Offset(1.02, 1.02)),
              const SizedBox(height: AppSpacing.md),
              Text(user.name, style: context.h2.copyWith(fontWeight: FontWeight.w900, fontSize: 26, letterSpacing: -0.5)),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildRoleChip(context, user),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleChip(BuildContext context, UserModel user) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Text(
        user.role == UserRole.student ? 'طالب متميز ✨' : 'مدرس نخبوي 👨‍🏫',
        style: context.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w900, fontSize: 11),
      ),
    );
  }

  Widget _buildLevelBadge(BuildContext context, UserModel user) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
      ),
      child: Text(
        'المستوى ${_calculateLevel(user.totalPoints)} 🏆',
        style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.w900, fontSize: 11),
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context, UserModel user) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            label: 'رصيد المحفظة: ${user.balance}',
            child: _statCard(context, '${user.balance}', 'المحفظة',
                Icons.account_balance_wallet_rounded, Colors.green),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Semantics(
            label: 'إجمالي النقاط: ${user.totalPoints}',
            child: _statCard(context, '${user.totalPoints}', 'النقاط',
                Icons.stars_rounded, Colors.amber),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Semantics(
            label: 'عدد الكورسات المشترك بها: ${user.enrolledCourses.length}',
            child: _statCard(context, '${user.enrolledCourses.length}', 'الكورسات',
                Icons.auto_stories_rounded, Colors.blue),
          ),
        ),
      ],
    );
  }

  Widget _statCard(BuildContext context, String value, String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(value, style: context.titleLarge.copyWith(fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(label, style: context.labelSmall.copyWith(color: context.textSecondary, fontWeight: FontWeight.bold)),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms).slideX(begin: 0.1, end: 0);
  }

  Widget _buildProgressCard(BuildContext context, UserModel user) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        children: [
          _progressRow(context, 'المهام المكتملة', '${user.completedItems.length}', Icons.check_circle_outline_rounded, Colors.green),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, thickness: 0.5),
          ),
          _progressRow(context, 'المستوى الحالي', _getLevelTitle(user.totalPoints), Icons.trending_up_rounded, Colors.blue),
        ],
      ),
    );
  }

  int _calculateLevel(int points) {
    if (points <= 0) return 1;
    return (points / 100).floor() + 1;
  }

  String _getLevelTitle(int points) {
    int level = _calculateLevel(points);
    if (level < 5) return 'مبتدئ طموح';
    if (level < 15) return 'طالب مجتهد';
    if (level < 30) return 'خبير المعرفة';
    return 'عبقري النخبة';
  }

  Widget _progressRow(BuildContext context, String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 16),
        Text(label, style: context.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(value, style: context.titleMedium.copyWith(fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }

  Widget _smallInfoTile(IconData icon, String label, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: (color ?? Colors.grey).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: (color ?? Colors.grey)),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: (color ?? Colors.grey))),
        ],
      ),
    );
  }

  Widget _buildSettingsList(BuildContext context, WidgetRef ref, UserModel user, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        children: [
          _buildSettingsTile(
            context,
            'تعديل الملف الشخصي ✏️',
            Icons.edit_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => StudentEditProfileScreen(user: user))),
          ),
          _buildSettingsTile(
            context,
            'المحفظة والشحن 💳',
            Icons.wallet_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen())),
          ),
          _buildSettingsTile(
            context,
            isDark ? 'الوضع المضيء ☀️' : 'الوضع المظلم 🌙',
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            () => ref.read(themeProvider.notifier).toggleTheme(),
          ),
          _buildSettingsTile(
            context,
            'أمان الحساب 🔒',
            Icons.security_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SecuritySettingsScreen())),
          ),
          _buildSettingsTile(
            context,
            'مركز الدعم 🎧',
            Icons.support_agent_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportCenterScreen())),
          ),
          _buildSettingsTile(
            context,
            'متجر المكافآت 🎁',
            Icons.shopping_bag_rounded,
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RewardsShopScreen())),
          ),
          _buildSettingsTile(
            context,
            'تواصل واتساب 💬',
            Icons.chat_bubble_outline_rounded,
            () => SupportService.launchWhatsApp(user),
            isLast: true,
          ),
        ],
      ),
    );
  }


  Widget _buildSettingsTile(BuildContext context, String title, IconData icon, VoidCallback onTap, {bool isLast = false}) {
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Icon(icon, color: AppColors.primary, size: 22),
          title: Text(title, style: context.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
        ),
        if (!isLast) Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Divider(height: 1, thickness: 0.5, color: context.borderColor)),
      ],
    );
  }


  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(title, style: context.titleLarge);
  }

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    final ok = await PremiumDialogs.showAction(
      context,
      'تسجيل الخروج',
      'هل أنت متأكد؟',
    );

    if (ok == true) {
      await ref.read(authControllerProvider.notifier).logout();

      if (!context.mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }
}
