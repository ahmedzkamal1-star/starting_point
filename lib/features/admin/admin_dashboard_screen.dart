import 'dart:ui' as ui;
import 'dart:ui';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/features/auth/login_screen.dart';
import '../../core/widgets/three_d_arrow_logo.dart';
import '../../core/models/user_role.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import 'package:one_pixel/core/utils/snackbar_utils.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import '../common/notifications_screen.dart';
import 'tabs/admin_home_tab.dart';
import 'tabs/admin_users_tab.dart';
import 'tabs/admin_security_tab.dart';
import 'tabs/admin_courses_tab.dart';
import 'tabs/admin_financials_tab.dart';
import 'tabs/admin_system_tab.dart';
import 'tabs/admin_analytics_tab.dart';
import 'tabs/admin_rewards_tab.dart';
import 'tabs/admin_support_tab.dart';
import 'screens/admin_profile_screen.dart';
import 'screens/admin_targeting_screen.dart';
import 'tabs/admin_chat_tab.dart'; // 🚀 Import dedicated Admin Chat Tab

// ═══════════════════════════════════════════════════════════════
//  AdminDashboardScreen - Premium CRM Edition
// ═══════════════════════════════════════════════════════════════
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> with TickerProviderStateMixin {
  int _currentIndex = 0;
  late List<AdminTab> _allTabs;

  @override
  void initState() {
    super.initState();
    _initializeTabs();
  }

  void _initializeTabs() {
    _allTabs = [
      // 1. الأساسية (Core)
      AdminTab(icon: Icons.dashboard_rounded, label: 'الرئيسية', index: 0, widget: AdminHomeTab(key: const ValueKey('admin_home'), onTabChange: _onTabRequest), section: 'الإدارة الأساسية 🚀'),
      AdminTab(icon: Icons.video_library_rounded, label: 'إدارة المحتوى', index: 1, widget: AdminCoursesTab(key: const ValueKey('admin_courses'))),
      AdminTab(icon: Icons.people_alt_rounded, label: 'الطلاب والمعلمين', index: 3, widget: AdminUsersTab(key: const ValueKey('admin_users'))),
      AdminTab(icon: Icons.forum_rounded, label: 'المجتمع والرسائل', index: 4, widget: const AdminChatTab(key: ValueKey('admin_chat_tab'))),
      
      // 2. المتابعة والمالية (Tracking & Financials)
      AdminTab(icon: Icons.analytics_rounded, label: 'تحليلات المنصة', index: 6, widget: const AdminAnalyticsTab(key: ValueKey('admin_analytics')), section: 'المتابعة والمالية 📊'),
      AdminTab(icon: Icons.account_balance_rounded, label: 'المركز المالي الشامل', index: 2, widget: AdminFinancialsTab(key: const ValueKey('admin_financials'))),
      AdminTab(icon: Icons.emoji_events_rounded, label: 'الجوائز والمتجر', index: 7, widget: const AdminRewardsTab(key: ValueKey('admin_rewards'))),
      
      // 3. الدعم والأمان (Support & Security)
      AdminTab(icon: Icons.headset_mic_rounded, label: 'الدعم والشكاوي', index: 8, widget: AdminSupportTab(key: const ValueKey('admin_support'), onTabChange: _onTabRequest), section: 'الأمان والتواصل 🛡️'),
      AdminTab(icon: Icons.gavel_rounded, label: 'الحماية والمخالفات', index: 5, widget: const AdminSecurityTab(key: ValueKey('admin_security'))),
      
      // 4. الإعدادات (Settings)
      AdminTab(icon: Icons.account_tree_rounded, label: 'إدارة التصنيفات', index: 10, widget: const AdminTargetingScreen(key: ValueKey('admin_targeting'), isTab: true), section: 'النظام ⚙️'),
      AdminTab(icon: Icons.settings_rounded, label: 'إعدادات النظام', index: 9, widget: const AdminSystemTab(key: ValueKey('admin_system'))),
    ];
  }

  void _onTabRequest(int index) {
    // العثور على التبويب الحقيقي بناءً على الـ index المخصص
    final targetIdx = _allTabs.indexWhere((t) => t.index == index);
    if (targetIdx != -1) {
      setState(() => _currentIndex = targetIdx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userAsync = ref.watch(userModelProvider);

    return userAsync.when(
      loading: () => Scaffold(backgroundColor: AppTheme.backgroundDark, body: const Center(child: CircularProgressIndicator())),
      error: (e, s) => Scaffold(body: Center(child: Text('خطأ: $e', style: const TextStyle(color: Colors.red)))),
      data: (user) {
        if (user == null) {
          return const Scaffold(
            backgroundColor: AppTheme.backgroundDark, 
            body: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: AppTheme.primaryColor),
                    SizedBox(height: 16),
                    Text('جاري مزامنة بيانات حسابك...', style: TextStyle(color: Colors.white)),
                  ],
                ),
              )
            )
          );
        }
        final bool isAdmin = user.role == UserRole.admin;
        final List<AdminTab> activeTabs = isAdmin 
            ? _allTabs 
            : _allTabs.where((t) => [0, 1, 4].contains(t.index)).toList();
        final int activeIdx = activeTabs.indexWhere((t) => t.index == _currentIndex);
        final int safeIndex = activeIdx != -1 ? activeIdx : 0;

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 1000;
            
            return Scaffold(
              backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
              appBar: isWide ? null : _buildAppBar(activeTabs[safeIndex].label, isDark),
              drawer: isWide ? null : _buildDrawer(isAdmin, activeTabs, _currentIndex, isDark, user),
              body: Directionality(
                textDirection: ui.TextDirection.rtl,
                child: Stack(
                  children: [
                    Row(
                      children: [
                        if (isWide)
                          SizedBox(
                            width: 300,
                            child: _buildDrawer(isAdmin, activeTabs, _currentIndex, isDark, user),
                          ),
                        
                        Expanded(
                          child: Container(
                            margin: EdgeInsets.all(isWide ? 16 : 0),
                            decoration: BoxDecoration(
                              color: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(isWide ? 32 : 0),
                              border: isWide ? Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)) : null,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(isWide ? 32 : 0),
                              child: Column(
                                children: [
                                  if (isWide) _buildWebHeader(activeTabs[safeIndex].label, isDark, user),
                                  Expanded(
                                    child: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 600),
                                      transitionBuilder: (child, animation) => FadeTransition(
                                        opacity: animation,
                                        child: SlideTransition(
                                          position: Tween<Offset>(begin: const Offset(0.05, 0), end: Offset.zero).animate(animation),
                                          child: child,
                                        ),
                                      ),
                                      child: activeTabs[safeIndex].widget,
                                    ),
                                  ),
                                ],
                              ),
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
        );
      },
    );
  }

  Widget _buildWebHeader(String title, bool isDark, dynamic user) {
    return Container(
      height: 85,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
          border: Border(bottom: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03))),
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Row(
            children: [
              // 🚀 Branding Section
              Row(
                children: [
                  const ThreeDArrowLogo(size: 42),
                  const SizedBox(width: 14),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('One Pixel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                      Text('Super Admin', style: TextStyle(fontSize: 10, color: const Color(0xFFF59E0B), fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                    ],
                  ),
                ],
              ),
              const SizedBox(width: 32),
              const VerticalDivider(indent: 28, endIndent: 28, width: 1, thickness: 0.5),
              const SizedBox(width: 32),
              
              // 📍 Current Tab Title
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
              const Spacer(),
              
              // 🔍 Search Hub
              _buildHeaderSearchBar(isDark),
              
              const SizedBox(width: 32),
              
              // 🛠 Action Capsules
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
                ),
                child: Row(
                  children: [
                    _headerActionBtn(
                      isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                      isDark,
                      false,
                      () => ref.read(themeProvider.notifier).toggleTheme(),
                    ),
                    const SizedBox(width: 4),
                    _headerActionBtn(
                      Icons.campaign_rounded, 
                      isDark, 
                      false, 
                      () {
                        // Trigger the announcement dialog from AdminHomeTab logic if possible, 
                        // or define it here. For simplicity, we'll use a local implementation or redirect.
                        _showGlobalAnnouncementDialog(context);
                      }
                    ),
                    const SizedBox(width: 4),
                    _headerActionBtn(
                      Icons.notifications_none_rounded, 
                      isDark, 
                      true, 
                      () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()))
                    ),
                    const SizedBox(width: 4),
                    _headerActionBtn(
                      Icons.settings_outlined, 
                      isDark, 
                      false, 
                      () => _onTabRequest(9) // الانتقال لتبويب النظام
                    ),
                  ],
                ),
              ),
              
              const SizedBox(width: 24),
              const VerticalDivider(indent: 30, endIndent: 30, width: 1, thickness: 0.5),
              const SizedBox(width: 24),
              
              // 👤 User Profile Brief
              _buildUserAvatar(user, 20),
              const SizedBox(width: 12),
              if (MediaQuery.of(context).size.width > 1200)
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.name ?? 'المدير', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                    Row(
                      children: [
                        Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        const Text('Online Now', style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSearchBar(bool isDark) {
    return Container(
      width: 320,
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.03)),
      ),
      child: TextField(
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          hintText: 'ابحث في النظام...',
          hintStyle: TextStyle(fontSize: 12, color: isDark ? Colors.white24 : Colors.grey.shade500),
          prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppTheme.primaryColor),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Widget _buildUserAvatar(dynamic user, double radius) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.5), width: 1.5),
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
        backgroundImage: (user.photoUrl != null && user.photoUrl!.isNotEmpty && user.photoUrl!.startsWith('http')) 
            ? NetworkImage(user.photoUrl!) 
            : (user.photoUrl != null && user.photoUrl!.isNotEmpty && user.photoUrl!.startsWith('file://'))
                ? FileImage(File(user.photoUrl!.replaceFirst('file://', '')))
                : null,
        child: (user.photoUrl == null || user.photoUrl!.isEmpty || (!user.photoUrl!.startsWith('http') && !user.photoUrl!.startsWith('file://')))
            ? Text(user.name?.isNotEmpty == true ? user.name![0].toUpperCase() : 'A',
                style: TextStyle(fontSize: radius * 0.9, fontWeight: FontWeight.w900, color: AppTheme.primaryColor))
            : null,
      ),
    );
  }

  Widget _headerActionBtn(IconData icon, bool isDark, bool hasAlert, VoidCallback onTap) {
    return Stack(
      children: [
        IconButton(
          icon: Icon(icon, size: 22, color: isDark ? Colors.white70 : Colors.black54),
          onPressed: onTap,
          visualDensity: VisualDensity.compact,
          splashRadius: 20,
        ),
        if (hasAlert)
          Positioned(
            top: 10,
            right: 10,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B), 
                shape: BoxShape.circle, 
                border: Border.all(color: isDark ? AppTheme.surfaceDark : Colors.white, width: 1.5)
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDrawer(bool isAdmin, List<AdminTab> activeTabs, int currentIndex, bool isDark, dynamic user) {
    return Container(
      width: 280,
      height: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
        border: Border(left: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03))),
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Column(
            children: [
              _buildUltraPremiumHeader(user, isDark),
              
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    ...activeTabs.map((tab) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (tab.section != null) _drawerSectionTitle(tab.section!),
                          _buildPremiumDrawerItem(
                            tab: tab,
                            isSelected: tab.index == currentIndex,
                            isDark: isDark,
                            isAdmin: isAdmin,
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
              
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: _buildLogoutButton(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUltraPremiumHeader(dynamic user, bool isDark) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminProfileScreen())),
      child: Container(
        height: 260,
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? AppTheme.surfaceDark : Colors.white,
        ),
        child: Stack(
          children: [
            Positioned(top: -50, right: -50, child: CircleAvatar(radius: 80, backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.05))),
            Positioned(bottom: 20, left: -20, child: CircleAvatar(radius: 40, backgroundColor: Colors.blue.withValues(alpha: 0.03))),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 40),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 95,
                        height: 95,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.3), width: 1.5),
                        ),
                      ).animate(onPlay: (c) => c.repeat()).rotate(duration: 10.seconds),
                      _buildUserAvatar(user, 42),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: isDark ? AppTheme.backgroundDark : Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.check_rounded, color: Colors.white, size: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user.name ?? 'مدير النظام',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      letterSpacing: -0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shield_rounded, color: AppTheme.primaryColor, size: 12),
                        const SizedBox(width: 6),
                        Text(
                          user.role == UserRole.admin ? 'SUPER ADMIN' : 'PROFESSOR',
                          style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  AppBar _buildAppBar(String title, bool isDark) {
    return AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
      centerTitle: true,
      elevation: 0,
      backgroundColor: isDark ? AppTheme.backgroundDark : Colors.white,
      actions: [
        IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())), icon: const Icon(Icons.notifications_active_rounded, color: AppTheme.primaryColor)),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildPremiumDrawerItem({required AdminTab tab, required bool isSelected, required bool isDark, required bool isAdmin}) {
    return InkWell(
      onTap: () {
        if (MediaQuery.of(context).size.width <= 1000) Navigator.pop(context);
        setState(() => _currentIndex = tab.index);
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: 300.ms,
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected 
              ? AppTheme.primaryColor 
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected ? [
            BoxShadow(
              color: AppTheme.primaryColor.withValues(alpha: 0.3),
              blurRadius: 15,
              offset: const Offset(0, 6),
            )
          ] : [],
        ),
        child: Row(
          children: [
            Icon(
              tab.icon, 
              color: isSelected ? Colors.white : (isDark ? Colors.white38 : Colors.grey.shade500),
              size: 20,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                tab.label,
                style: TextStyle(
                  color: isSelected ? Colors.white : (isDark ? Colors.white60 : Colors.black87),
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                  fontSize: 14,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            FutureBuilder<int>(
              future: _getBadgeCount(tab.label, isAdmin),
              builder: (context, snapshot) {
                if (!snapshot.hasData || snapshot.data == 0) return const SizedBox.shrink();
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white.withValues(alpha: 0.2) : Colors.redAccent.withValues(alpha: 0.1), 
                    borderRadius: BorderRadius.circular(10), 
                  ),
                  child: Text('${snapshot.data}', style: TextStyle(color: isSelected ? Colors.white : Colors.redAccent, fontSize: 9, fontWeight: FontWeight.w900)),
                );
              },
            ),
          ],
        ),
      ),
    ).animate(target: isSelected ? 1 : 0).scale(begin: const Offset(0.98, 0.98), end: const Offset(1.0, 1.0));
  }

  Widget _buildLogoutButton(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: isDark ? 0.1 : 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
          child: const Icon(Icons.power_settings_new_rounded, color: Colors.white, size: 18),
        ),
        title: const Text('خروج آمن', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 14)),
        subtitle: Text('نسخة v3.5.0 Premium', style: TextStyle(color: Colors.redAccent.withValues(alpha: 0.5), fontSize: 10)),
        onTap: () async {
          await ref.read(authControllerProvider.notifier).logout();
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
          }
        },
      ),
    ).animate().fadeIn(delay: 800.ms).moveY(begin: 20, end: 0);
  }

  Widget _drawerSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Text(title, style: TextStyle(color: Colors.grey.withValues(alpha: 0.5), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
    );
  }

  void _showGlobalAnnouncementDialog(BuildContext context) {
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.campaign_rounded, color: Colors.orange, size: 24),
              ),
              const SizedBox(width: 12),
              const Text('بث إشعار عام 📢', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('سيتم إرسال هذا الإشعار فوراً لجميع طلاب المنصة.', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 20),
              TextField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: 'عنوان الإشعار',
                  hintText: 'مثال: تحديث جديد في المنصة',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: messageController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'نص الرسالة',
                  hintText: 'اكتب تفاصيل الإشعار هنا...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: isLoading ? null : () async {
                if (titleController.text.trim().isEmpty || messageController.text.trim().isEmpty) return;
                setDialogState(() => isLoading = true);
                try {
                  // Assuming AnnouncementService exists as seen in HomeTab
                  // If not, we would use Supabase directly.
                  await Supabase.instance.client.from('announcements').insert({
                    'title': titleController.text.trim(),
                    'message': messageController.text.trim(),
                    'created_at': DateTime.now().toIso8601String(),
                  });
                  
                  if (context.mounted) {
                    Navigator.pop(context);
                    showSuccessSnackBar(context, 'تم بث الإشعار بنجاح! 🚀');
                  }
                } catch (e) {
                  if (context.mounted) showErrorSnackBar(context, 'فشل الإرسال: $e');
                } finally {
                  if (context.mounted) setDialogState(() => isLoading = false);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: isLoading 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('إرسال الآن ✅', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Future<int>? _getBadgeCount(String label, bool isAdmin) async {
    if (!isAdmin) return 0;
    try {
      switch (label) {
        case 'المجتمع والرسائل':
          final res = await Supabase.instance.client.from('chat_groups').select('id').eq('is_approved', false);
          return res.length;
        case 'الحماية والمخالفات':
          final res = await Supabase.instance.client.from('violations').select('id').eq('status', 'pending');
          return res.length;
        case 'الدعم والشكاوي':
          final res = await Supabase.instance.client.from('complaints').select('id').eq('status', 'pending');
          return res.length;
        case 'المركز المالي الشامل':
          final res = await Supabase.instance.client.from('recharge_requests').select('id').eq('status', 'pending');
          return res.length;
      }
    } catch (_) {}
    return 0;
  }
}

class AdminTab {
  final IconData icon; 
  final String label; 
  final int index; 
  final Widget widget;
  final String? section;

  const AdminTab({
    required this.icon, 
    required this.label, 
    required this.index, 
    required this.widget,
    this.section,
  });
}
