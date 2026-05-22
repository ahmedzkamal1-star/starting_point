import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:one_pixel/core/widgets/premium_widgets.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:one_pixel/core/theme/app_theme.dart';
import 'package:one_pixel/features/student/tabs/student_home_main.dart';
import 'package:one_pixel/features/student/tabs/my_learning_tab.dart';
import 'package:one_pixel/features/student/tabs/student_profile_tab.dart';
import 'package:one_pixel/features/student/tabs/leaderboard_tab.dart';
import 'package:one_pixel/features/chat/community_chat_tab.dart';
import 'package:one_pixel/core/widgets/user_status_guard.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:one_pixel/features/auth/providers/auth_provider.dart';
import 'package:one_pixel/features/common/notifications_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:one_pixel/core/providers/theme_provider.dart';
import 'package:one_pixel/core/theme/app_design_system.dart';
import 'package:one_pixel/core/widgets/three_d_arrow_logo.dart';
import 'package:one_pixel/features/student/screens/support_center_screen.dart';

// ═══════════════════════════════════════════════════════════════
//  StudentDashboardScreen - Premium Glassmorphism Edition
// ═══════════════════════════════════════════════════════════════
class StudentDashboardScreen extends ConsumerStatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  ConsumerState<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends ConsumerState<StudentDashboardScreen> {
  int _currentIndex = 0;

  final List<NavItem> _navItems = const [
    NavItem(icon: Icons.home_rounded, activeIcon: Icons.home_rounded, label: 'الرئيسية'),
    NavItem(icon: Icons.menu_book_rounded, activeIcon: Icons.menu_book_rounded, label: 'دروسي'),
    NavItem(icon: Icons.emoji_events_rounded, activeIcon: Icons.emoji_events_rounded, label: 'الأوائل'),
    NavItem(icon: Icons.forum_rounded, activeIcon: Icons.forum_rounded, label: 'المجتمع'),
    NavItem(icon: Icons.person_rounded, activeIcon: Icons.person_rounded, label: 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return UserStatusGuard(
      child: Directionality(
        textDirection: ui.TextDirection.rtl,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth > 1000;
            
            return Scaffold(
              backgroundColor: isDark ? AppTheme.backgroundDark : const Color(0xFFF8FAFC),
              floatingActionButton: null,
              body: Directionality(
                textDirection: ui.TextDirection.rtl,
                child: Stack(
                  children: [
                    // 1. Clean Professional Background
                    Container(color: context.bgColor),
                    
                    Row(
                      children: [
                        if (isWide) _buildDesktopSidebar(isDark),
                        Expanded(
                          child: Column(
                            children: [
                              if (isWide) _buildDesktopContentHeader(isDark),
                              Expanded(
                                child: Stack(
                                  children: [
                                    AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 400),
                                      switchInCurve: Curves.easeOutCubic,
                                      switchOutCurve: Curves.easeInCubic,
                                      transitionBuilder: (Widget child, Animation<double> animation) {
                                        return FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        );
                                      },
                                      child: [
                                        const StudentHomeTab(key: ValueKey('home')),
                                        const MyLearningTab(key: ValueKey('learning')),
                                        const LeaderboardTab(key: ValueKey('leaderboard')),
                                        const CommunityChatTab(key: ValueKey('community')),
                                        const StudentProfileTab(key: ValueKey('profile')),
                                      ][_currentIndex],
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
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }
        ),
      ),
    );
  }

  Widget _buildDesktopSidebar(bool isDark) {
    final user = ref.watch(userModelProvider).value;
    
    return Container(
      width: 300, // Slightly wider for Pro feel
      height: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.9),
        border: Border(left: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
      ),
      child: ClipRRect(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Column(
            children: [
              const SizedBox(height: 40),
              _buildBrandingHeader(isDark),
              
              const SizedBox(height: 30),
              
              // New: User Profile Card in Sidebar
              if (user != null)
                Animate(
                  effects: [FadeEffect(delay: const Duration(milliseconds: 200)), SlideEffect(begin: const Offset(-0.1, 0))],
                  child: _buildUserProfileCard(user, isDark)
                ),
              
              const SizedBox(height: 30),
              
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildSidebarSectionLabel('القائمة الرئيسية'),
                    ...List.generate(4, (index) {
                      final item = _navItems[index];
                      return _buildPremiumNavItem(item, _currentIndex == index, index, isDark);
                    }),
                    const SizedBox(height: 24),
                    _buildSidebarSectionLabel('الحساب والاشتراك'),
                    _buildPremiumNavItem(_navItems[4], _currentIndex == 4, 4, isDark),
                  ],
                ),
              ),
              
              // Bottom Section Info
              _buildSidebarFooter(isDark),
              
              const Divider(indent: 30, endIndent: 30, thickness: 0.5, height: 40),
              
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                child: _buildLogoutTile(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserProfileCard(dynamic user, bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark 
            ? [Colors.white.withValues(alpha: 0.05), Colors.white.withValues(alpha: 0.01)]
            : [AppTheme.primaryColor.withValues(alpha: 0.05), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white10 : AppTheme.primaryColor.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.primaryColor, width: 2),
              image: user.photoUrl != null 
                ? DecorationImage(image: NetworkImage(user.photoUrl!), fit: BoxFit.cover)
                : null,
            ),
            child: user.photoUrl == null 
              ? const Icon(Icons.person_rounded, color: AppTheme.primaryColor)
              : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  user.role == 'admin' ? 'مدير المنصة' : 'طالب متميز',
                  style: TextStyle(color: AppTheme.primaryColor, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          if (user.isPremium)
            const Icon(Icons.verified_rounded, color: Colors.amber, size: 18),
        ],
      ),
    );
  }

  Widget _buildSidebarFooter(bool isDark) {
    final user = ref.watch(userModelProvider).value;
    
    final userName = user?.name ?? 'طالب';
    
    return InkWell(
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportCenterScreen()));
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.support_agent_rounded, color: Colors.green, size: 20),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('الدعم الفني', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                  Text('متصل الآن ✅', style: TextStyle(fontSize: 9, color: Colors.green, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopContentHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _navItems[_currentIndex].label,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: -1.0),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          
          const SizedBox(width: 20),
          
          // Custom Search Bar for Desktop - Made Responsive
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'ابحث عن كورس، مدرس، أو موضوع...',
                  hintStyle: TextStyle(fontSize: 13, color: Colors.grey.withValues(alpha: 0.5)),
                  border: InputBorder.none,
                  icon: Icon(Icons.search_rounded, color: Colors.grey.withValues(alpha: 0.5), size: 20),
                ),
              ),
            ),
          ),
          
          const SizedBox(width: 20),
          
          // Theme Toggle
          _buildHeaderIconButton(
            icon: isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            onTap: () => ref.read(themeProvider.notifier).toggleTheme(),
            isDark: isDark,
          ),
          
          const SizedBox(width: 12),
          
          // Notifications
          _buildHeaderIconButton(
            icon: Icons.notifications_none_rounded,
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen()));
            },
            isDark: isDark,
            hasBadge: true,
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderIconButton({required IconData icon, required VoidCallback onTap, required bool isDark, bool hasBadge = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, color: isDark ? Colors.white70 : Colors.black87, size: 22),
            if (hasBadge)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandingHeader(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          const ThreeDArrowLogo(size: 35),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'One Pixel',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.5),
              ),
              Text(
                'منصة الطالب الذكية',
                style: TextStyle(fontSize: 10, color: Colors.grey.withValues(alpha: 0.8), fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int? _hoverIndex;

  Widget _buildPremiumNavItem(NavItem item, bool isSelected, int index, bool isDark) {
    final bool isHovered = _hoverIndex == index;
    
    return Semantics(
      label: 'نقر للانتقال إلى ${item.label}',
      selected: isSelected,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hoverIndex = index),
        onExit: (_) => setState(() => _hoverIndex = null),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => setState(() => _currentIndex = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isSelected 
                  ? AppTheme.primaryColor 
                  : (isHovered ? AppTheme.primaryColor.withValues(alpha: 0.1) : Colors.transparent),
              borderRadius: BorderRadius.circular(20),
              boxShadow: isSelected ? [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ] : [],
            ),
            child: Row(
              children: [
                Icon(
                  isSelected ? item.activeIcon : item.icon,
                  color: isSelected ? Colors.white : (isHovered ? AppTheme.primaryColor : (isDark ? Colors.white38 : Colors.grey.shade500)),
                  size: 20,
                ),
                const SizedBox(width: 16),
                Text(
                  item.label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : (isHovered ? (isDark ? Colors.white : Colors.black) : (isDark ? Colors.white60 : Colors.black87)),
                    fontWeight: (isSelected || isHovered) ? FontWeight.w800 : FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          color: Colors.grey.withValues(alpha: 0.5),
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildLogoutTile(bool isDark) {
    return InkWell(
      onTap: () => Supabase.instance.client.auth.signOut(),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.red.withValues(alpha: 0.1)),
        ),
        child: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent, size: 20),
            SizedBox(width: 12),
            Text('خروج آمن', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w900, fontSize: 13)),
          ],
        ),
      ),
    );
  }


  Future<void> _launchWhatsApp(String name) async {
    String phone = "201012345678"; // Fallback
    try {
      final res = await Supabase.instance.client
          .from('app_settings')
          .select('value')
          .eq('key', 'support_whatsapp')
          .maybeSingle();
      if (res != null) phone = res['value'];
    } catch (e) {
      debugPrint('Error fetching support phone: $e');
    }

    final user = ref.read(userModelProvider).value;
    final userName = user?.name ?? 'طالب';
    final message = "مرحباً، أنا الطالب $userName، أرغب في الاستفسار عن...";
    
    // تنظيف الرقم وتصحيح الصيغة الدولية
    String cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('01') && cleanPhone.length == 11) {
      cleanPhone = '20$cleanPhone';
    } else if (cleanPhone.startsWith('00')) {
      cleanPhone = cleanPhone.substring(2);
    }

    final url = "https://wa.me/$cleanPhone?text=${Uri.encodeComponent(message)}";
    
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildGlassNavBar(bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: context.surfaceColor.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 20, offset: const Offset(0, 10))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(_navItems.length, (index) {
                final isSelected = _currentIndex == index;
                final item = _navItems[index];

                return GestureDetector(
                  onTap: () {
                    if (_currentIndex != index) {
                      HapticFeedback.selectionClick();
                      setState(() => _currentIndex = index);
                    }
                  },
                  child: _buildNavItem(
                    icon: isSelected ? item.activeIcon : item.icon,
                    title: item.label,
                    active: isSelected,
                    isDark: isDark,
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String title,
    required bool active,
    required bool isDark,
  }) {
    return AnimatedScale(
      duration: const Duration(milliseconds: 300),
      scale: active ? 1.05 : 1.0,
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: AppThemeAnimations.normal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.primary.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: active ? AppColors.primary : context.textSecondary.withValues(alpha: 0.5),
            ).animate(target: active ? 1 : 0).shimmer(duration: 800.ms, color: Colors.white.withValues(alpha: 0.2)),
            const SizedBox(height: 2),
            Text(
              title,
              style: context.caption.copyWith(
                color: active ? AppColors.primary : context.textSecondary.withValues(alpha: 0.6),
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (active)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 4, height: 4,
                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              ).animate().scale(duration: 200.ms, curve: Curves.easeOut),
          ],
        ),
      ),
    );
  }

}

class NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const NavItem({required this.icon, required this.activeIcon, required this.label});
}
