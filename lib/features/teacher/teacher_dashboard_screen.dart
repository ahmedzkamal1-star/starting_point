import 'dart:ui';
import 'dart:ui' as ui;
import 'package:intl/intl.dart' as intl;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/theme/app_theme.dart';
import 'tabs/teacher_home_tab.dart';
import 'tabs/my_courses_tab.dart';
import '../chat/community_chat_tab.dart';
import 'tabs/teacher_profile_tab.dart';
import '../admin/screens/admin_add_course_screen.dart';
import '../auth/providers/auth_provider.dart';
import '../../core/widgets/user_status_guard.dart';
import '../auth/login_screen.dart';

// ═══════════════════════════════════════════════════════════════
//  TeacherDashboardScreen - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends ConsumerState<TeacherDashboardScreen> with TickerProviderStateMixin {
  int _currentIndex = 0;

  final List<Widget> _tabs = const [
    TeacherHomeTab(),
    MyCoursesTab(),
    CommunityChatTab(),
    TeacherProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userAsync = ref.watch(userModelProvider);

    return userAsync.when(
      loading: () => Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        body: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryColor)),
      ),
      error: (e, s) => Scaffold(body: Center(child: Text('خطأ: $e'))),
      data: (user) {
        if (user == null) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppTheme.primaryColor),
                  SizedBox(height: 16),
                  Text('جاري مزامنة بيانات حسابك...', style: TextStyle(color: Colors.grey)),
                ],
              )
            )
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 1000;
            
            return Directionality(
              textDirection: ui.TextDirection.rtl,
              child: Scaffold(
                backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF1F5F9),
                extendBody: true,
                body: Stack(
                  children: [
                    Row(
                      children: [
                        if (isWide) _buildDesktopSidebar(isDark, user),
                        Expanded(
                          child: Container(
                            margin: isWide ? const EdgeInsets.all(16) : EdgeInsets.zero,
                            decoration: isWide ? BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                            ) : null,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(isWide ? 32 : 0),
                              child: Column(
                                children: [
                                  if (isWide) _buildWebHeader(isDark, user),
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
                                      child: _tabs[_currentIndex],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!isWide)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: _buildGlassNavBar(isDark),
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

  Widget _buildGlassNavBar(bool isDark) {
    final items = [
      (Icons.analytics_rounded, 'إحصائيات'),
      (Icons.video_collection_rounded, 'كورساتي'),
      (Icons.hub_rounded, 'المجتمع'),
      (Icons.manage_accounts_rounded, 'حسابي'),
    ];

    return Container(
      height: 75,
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.95) : Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.06),
            blurRadius: 25,
            offset: const Offset(0, 10),
          )
        ],
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.03)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(items.length, (index) {
                final isSelected = _currentIndex == index;
                return InkWell(
                  onTap: () {
                    if (_currentIndex != index) {
                      HapticFeedback.lightImpact();
                      setState(() => _currentIndex = index);
                    }
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.fastOutSlowIn,
                    padding: EdgeInsets.symmetric(horizontal: isSelected ? 16 : 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.primaryColor.withValues(alpha: 0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(items[index].$1, 
                          color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white38 : Colors.black38), 
                          size: isSelected ? 24 : 22),
                        const SizedBox(height: 4),
                        Text(items[index].$2, 
                          style: TextStyle(
                            color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white38 : Colors.black38), 
                            fontSize: 9, 
                            fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                            letterSpacing: -0.2
                          )),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar(bool isDark, dynamic user) {
    return Container(
      width: 280,
      height: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.8),
        border: Border(left: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Column(
            children: [
              const SizedBox(height: 60),
              _buildTeacherSidebarProfile(user, isDark),
              const SizedBox(height: 50),
              
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _sidebarItem(0, Icons.analytics_rounded, 'لوحة التحكم'),
                    _sidebarItem(1, Icons.video_library_rounded, 'إدارة الكورسات'),
                    _sidebarItem(2, Icons.forum_rounded, 'دردشة المجتمع'),
                    _sidebarItem(3, Icons.person_rounded, 'الملف الشخصي'),
                  ],
                ),
              ),
              
              _sidebarLogout(isDark),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherSidebarProfile(dynamic user, bool isDark) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF6366F1)]),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withValues(alpha: 0.2),
                blurRadius: 20,
                spreadRadius: 2,
              )
            ],
          ),
          child: CircleAvatar(
            radius: 45,
            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            backgroundImage: (user.photoUrl != null && user.photoUrl!.isNotEmpty) ? NetworkImage(user.photoUrl!) : null,
            child: (user.photoUrl == null || user.photoUrl!.isEmpty) ? const Icon(Icons.person, color: AppTheme.primaryColor, size: 45) : null,
          ),
        ).animate().scale(delay: 200.ms, duration: 600.ms, curve: Curves.easeOutBack),
        const SizedBox(height: 18),
        Text(user.name ?? 'المعلم المتميز', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppTheme.primaryColor.withValues(alpha: 0.1), Colors.purple.withValues(alpha: 0.05)]),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
          ),
          child: const Text('نخبة المعلمين المعتمدين ✨', style: TextStyle(color: AppTheme.primaryColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
        ),
      ],
    );
  }

  Widget _sidebarItem(int index, IconData icon, String label) {
    bool isSel = _currentIndex == index;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: () => setState(() => _currentIndex = index),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: 300.ms,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSel ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            boxShadow: isSel ? [
              BoxShadow(
                color: AppTheme.primaryColor.withValues(alpha: 0.3),
                blurRadius: 15,
                offset: const Offset(0, 6),
              )
            ] : [],
          ),
          child: Row(
            children: [
              Icon(icon, color: isSel ? Colors.white : (isDark ? Colors.white38 : Colors.grey.shade500), size: 20),
              const SizedBox(width: 16),
              Text(label, style: TextStyle(
                color: isSel ? Colors.white : (isDark ? Colors.white60 : Colors.black87), 
                fontWeight: isSel ? FontWeight.w900 : FontWeight.bold, 
                fontSize: 14,
                letterSpacing: -0.5,
              )),
            ],
          ),
        ),
      ),
    ).animate(target: isSel ? 1 : 0).scale(begin: const Offset(0.98, 0.98), end: const Offset(1.0, 1.0));
  }

  Widget _sidebarLogout(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.withValues(alpha: 0.1)),
        ),
        child: ListTile(
          onTap: () => ref.read(authControllerProvider.notifier).logout(),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 22),
          title: const Text('خروج آمن', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      ),
    );
  }

  Widget _buildWebHeader(bool isDark, dynamic user) {
    return Container(
      height: 90,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.02) : Colors.white.withValues(alpha: 0.8), 
        border: Border(bottom: BorderSide(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05)))
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('لوحة التحكم التعليمية 👨‍🏫', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                  Text(intl.DateFormat('EEEE, d MMMM', 'ar').format(DateTime.now()), style: TextStyle(fontSize: 11, color: isDark ? Colors.white38 : Colors.grey.shade500, fontWeight: FontWeight.bold)),
                ],
              ),
              const Spacer(),
              // تمت إزالة الاسم والصورة من هنا لمنع التكرار مع القائمة الجانبية
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.workspace_premium_rounded, color: AppTheme.primaryColor, size: 18),
                    SizedBox(width: 8),
                    Text('نسخة المعلم الاحترافية', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
